defmodule Foreman.SessionReportTest do
  use Foreman.DataCase, async: false
  alias Foreman.{AgentCommands, AgentSessions}

  defp session(name, attrs \\ %{}) do
    {:ok, row} =
      AgentSessions.create(
        Map.merge(
          %{
            name: name,
            kind: "build",
            harness: "pi",
            tmux_server: "default",
            pane_id: "%22"
          },
          attrs
        )
      )

    row
  end

  defp report(name, state, seq, extra \\ %{}) do
    AgentCommands.execute(
      Map.merge(
        %{
          "action" => "session_report",
          "session" => name,
          "state" => state,
          "seq" => seq
        },
        extra
      )
    )
  end

  test "a report reuses a rule card and removes its rule ownership" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("manual", %{harness: "claude", project: "sample", ticket: "s-1"})

    Repo.transaction(fn ->
      Foreman.SessionWaiting.lock(row.project)

      Foreman.SessionWaiting.observe_rule(
        row,
        %{signal: :rule, status: :waiting, kind: :permission, rule_id: "bash_permission"},
        %{pid: "1234"}
      )
    end)

    assert [card] = AgentSessions.open_cards(row.id)
    assert {200, _} = report(row.name, "waiting", 1, %{"kind" => "permission"})
    assert [same] = AgentSessions.open_cards(row.id)
    assert same.id == card.id
    assert same.facts["source"] == "report"
    refute Map.has_key?(same.facts, "rule_id")
  end

  test "lower and equal counters cannot change state or report time" do
    row = session("build")
    assert {200, _} = report("build", "working", 42)
    stored = AgentSessions.get(row.id)

    for seq <- [41, 42] do
      assert {200, %{ignored: true}} = report("build", "idle", seq)
      assert AgentSessions.get(row.id) == stored
    end
  end

  test "unknown and ended names are refused, never resolved from a pane" do
    row = session("build")
    AgentSessions.end_session(row)

    for name <- ["unknown", "build"] do
      assert {422, %{error: "unknown_session", message: message}} = report(name, "idle", 1)
      assert message =~ "No live session"
    end
  end

  for {kind, reason} <- [
        {"permission", "permission"},
        {"question", "input"},
        {"usage_limit", "usage_limit"}
      ] do
    test "#{kind} opens one waiting card and working closes it" do
      Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
      row = session("build", %{project: "sample", ticket: "s-1"})
      assert {200, _} = report("build", "waiting", 1, %{"kind" => unquote(kind)})
      assert [card] = AgentSessions.open_cards(row.id)
      assert [pending] = Foreman.SessionWaiting.pending({"sample", "s-1"}, "build")
      assert pending.id == card.id
      assert card.kind == "session_waiting"
      assert card.facts["reason"] == unquote(reason)
      assert AgentSessions.get(row.id).state == "waiting." <> unquote(kind)
      assert {200, _} = report("build", "waiting", 2, %{"kind" => unquote(kind)})
      assert [same] = AgentSessions.open_cards(row.id)
      assert same.id == card.id
      assert {200, %{state: "working"}} = report("build", "working", 3)
      assert AgentSessions.open_cards(row.id) == []
      assert Foreman.Requests.get(card.id).state == "superseded"
    end
  end

  test "a new agent start resets the counter, but a delayed report from the old start cannot" do
    row = session("build")
    old = DateTime.utc_now() |> DateTime.add(-60) |> DateTime.to_iso8601()
    new = DateTime.utc_now() |> DateTime.add(-30) |> DateTime.to_iso8601()
    assert {200, _} = report("build", "working", 99, %{"started_at" => old})
    assert {200, %{state: "idle"}} = report("build", "idle", 0, %{"started_at" => new})
    stored = AgentSessions.get(row.id)
    assert stored.report_seq == 0
    assert {200, %{ignored: true}} = report("build", "working", 100, %{"started_at" => old})
    assert {200, %{ignored: true}} = report("build", "working", 101)
    assert AgentSessions.get(row.id) == stored
  end

  test "a coordinator usage report belongs to the coordinator, not its build" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])

    parent =
      session("coordinator", %{
        kind: "main_coordinator",
        harness: "claude",
        project: "sample",
        ticket: "s-1"
      })

    child = session("build", %{parent_id: parent.id, project: "sample", ticket: "s-1"})
    assert {200, _} = report("coordinator", "waiting", 1, %{"kind" => "usage_limit"})
    assert [_] = AgentSessions.open_cards(parent.id)
    assert AgentSessions.open_cards(child.id) == []
    assert AgentSessions.get(child.id).state == "starting"
  end

  test "only supported agents can report" do
    row = session("shell", %{harness: nil})
    assert {422, %{error: :unsupported_harness}} = report("shell", "idle", 1)
    assert AgentSessions.get(row.id).report_seq == nil
  end

  test "repeated idle reports keep the time in the current state" do
    row = session("build")
    assert {200, _} = report("build", "idle", 1)
    at = AgentSessions.get(row.id).state_at
    assert {200, _} = report("build", "idle", 2)
    assert AgentSessions.get(row.id).state_at == at
  end

  test "a stored waiting report yields after two conflicts and a new counter wins again" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})
    assert {200, _} = report("build", "waiting", 1, %{"kind" => "permission"})
    pane = %{pane: "%22", panes: "1", activity: "1", title: "", command: "pi"}
    now = DateTime.add(DateTime.utc_now(), 1)
    history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], %{}, now: now)
    assert AgentSessions.get(row.id).status_signal == "report"
    history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], history, now: now)
    assert AgentSessions.get(row.id).status_signal == "activity"
    assert AgentSessions.get(row.id).state == "working"
    assert AgentSessions.open_cards(row.id) == []
    assert {200, _} = report("build", "idle", 2)
    _history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], history, now: now)
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).status_signal == "report"
  end

  test "a restart can reuse a yielded counter and still wins the next read" do
    row = session("build")
    old = DateTime.utc_now() |> DateTime.add(-60) |> DateTime.to_iso8601()
    new = DateTime.utc_now() |> DateTime.add(-30) |> DateTime.to_iso8601()
    assert {200, _} = report("build", "idle", 0, %{"started_at" => old})
    pane = %{pane: "%22", panes: "1", activity: "1", title: "", command: "pi"}
    now = DateTime.add(DateTime.utc_now(), 1)
    history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], %{}, now: now)
    history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], history, now: now)
    assert AgentSessions.get(row.id).status_signal == "activity"
    assert {200, _} = report("build", "idle", 0, %{"started_at" => new})
    _history = AgentSessions.observe_panes([AgentSessions.get(row.id)], [pane], history, now: now)
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).status_signal == "report"
  end

  test "the report card targets its pane even when the coordinator pane is active" do
    runner = fn _, args, _ ->
      cond do
        "list-panes" in args ->
          {"project\tcoordinator\t@1\t%21\t100\t1\nproject\tcoordinator\t@1\t%22\t101\t0\n", 0}

        "capture-pane" in args ->
          assert List.last(args) == "%22"
          {"Usage limit", 0}
      end
    end

    assert {:ok, %{"pane" => "%22", "window" => "%22"}} =
             Foreman.SessionTmux.external_target("%22", runner: runner)
  end

  test "a waiting report reuses an ask card and idle closes it" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})

    {:ok, card} =
      Foreman.Requests.create({"sample", "s-1"}, "session_waiting", %{
        "session" => row.name,
        "facts" => %{"reason" => "permission", "target" => "external", "window" => "%22"}
      })

    assert {200, _} = report("build", "waiting", 1, %{"kind" => "permission"})
    assert [same] = AgentSessions.open_cards(row.id)
    assert same.id == card.id

    Foreman.SessionWaiting.reconcile_external(
      runner: fn _, _, _ -> flunk("report must not read a screen") end
    )

    assert [_] = AgentSessions.open_cards(row.id)
    assert {200, %{state: "idle"}} = report("build", "idle", 2)
    assert AgentSessions.open_cards(row.id) == []
  end

  test "an ended reported session does not leave its card pending" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})
    assert {200, _} = report("build", "waiting", 1, %{"kind" => "permission"})
    AgentSessions.end_session(row)

    Foreman.SessionWaiting.reconcile_external(
      runner: fn _, _, _ -> flunk("ended session needs no capture") end
    )

    assert AgentSessions.open_cards(row.id) == []
  end

  test "Continue on a reported usage limit checks the registered pane before typing" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})
    assert {200, _} = report("build", "waiting", 1, %{"kind" => "usage_limit"})
    [card] = AgentSessions.open_cards(row.id)
    parent = self()
    editor = start_supervised!({Agent, fn -> "" end})

    runner = fn _, args, _ ->
      cond do
        "list-panes" in args ->
          {"project\tcoordinator\t@1\t%21\t100\t1\nproject\tcoordinator\t@1\t%22\t101\t0\n", 0}

        "capture-pane" in args ->
          refute "-e" in args
          {"Usage limit\n───\n#{Agent.get(editor, & &1)}\n───\nfooter", 0}

        "send-keys" in args ->
          if "-l" in args, do: Agent.update(editor, fn _ -> List.last(args) end)
          send(parent, {:typed, args})
          {"", 0}
      end
    end

    old = Application.get_env(:foreman, :session_report_tmux)
    Application.put_env(:foreman, :session_report_tmux, runner: runner)
    on_exit(fn -> Application.put_env(:foreman, :session_report_tmux, old) end)
    assert {200, _} = report("build", "waiting", 2, %{"kind" => "usage_limit"})

    assert {:ok, _} = Foreman.SessionWaiting.continue(card.id, runner: runner)
    assert_received {:typed, ["-N", "-L", _, "send-keys", "-t", "%22", "-l", "--", "continue"]}
    assert_received {:typed, ["-N", "-L", _, "send-keys", "-t", "%22", "Enter"]}
    Agent.update(editor, fn _ -> "" end)

    replaced = fn command, args, opts ->
      {text, status} = runner.(command, args, opts)
      {String.replace(text, "101", "102"), status}
    end

    assert {:error, :invalid_window} = Foreman.SessionWaiting.continue(card.id, runner: replaced)
    refute_received {:typed, _}
    AgentSessions.end_session(row)
    assert {:error, :invalid_window} = Foreman.SessionWaiting.continue(card.id, runner: runner)
    refute_received {:typed, _}
  end

  test "a waiting report without a ticket updates status without a card" do
    row = session("build")

    assert {200, %{state: "waiting.question"}} =
             report("build", "waiting", 1, %{"kind" => "question"})

    assert AgentSessions.get(row.id).report_state == "waiting.question"
    assert AgentSessions.open_cards(row.id) == []
  end

  test "a refused card rolls back the report and its counter" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "closed", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})

    assert {422, %{error: :ticket_finished}} =
             report("build", "waiting", 1, %{"kind" => "permission"})

    assert AgentSessions.get(row.id).state == "starting"
    assert AgentSessions.get(row.id).report_seq == nil
    assert AgentSessions.open_cards(row.id) == []
  end

  test "a report does not close an unrelated approval card" do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    row = session("build", %{project: "sample", ticket: "s-1"})

    {:ok, card} =
      Foreman.Requests.create({"sample", "s-1"}, "chore", %{
        "session" => row.name,
        "facts" => %{"question" => "Sign in", "steps" => ["Sign in"]}
      })

    assert {200, _} = report("build", "working", 1)
    assert Foreman.Requests.get(card.id).state == "pending"
    assert AgentSessions.label_facts(AgentSessions.get(row.id)).open_cards == 1
  end

  test "the board rejects malformed reports independently of CLI validation" do
    row = session("build")

    for {state, seq, extra} <- [
          {"broken", 1, %{}},
          {"waiting", 1, %{}},
          {"working", -1, %{}},
          {"idle", 1, %{"kind" => "permission"}},
          {"idle", 1, %{"started_at" => "bad"}}
        ] do
      assert {422, %{error: :invalid_report}} = report("build", state, seq, extra)
    end

    assert AgentSessions.get(row.id).report_seq == nil
  end

  test "JavaScript start timestamps with millisecond precision are accepted" do
    row = session("build")

    start =
      DateTime.utc_now()
      |> DateTime.add(-1)
      |> DateTime.truncate(:millisecond)
      |> DateTime.to_iso8601()

    assert {200, %{state: "idle"}} = report("build", "idle", 0, %{"started_at" => start})
    assert %DateTime{} = AgentSessions.get(row.id).report_started_at
  end

  test "a pane build reports by name and stores its report immediately" do
    parent =
      session("coordinator", %{kind: "main_coordinator", harness: "claude", pane_id: "%21"})

    row = session("build", %{parent_id: parent.id})
    before = DateTime.utc_now()
    assert {200, %{state: "idle"}} = report("build", "idle", 42)
    stored = AgentSessions.get(row.id)
    assert stored.state == "idle"
    assert stored.report_state == "idle"
    assert stored.report_seq == 42
    assert DateTime.compare(stored.report_at, before) != :lt
    assert stored.status_signal == "report"
    assert AgentSessions.get(parent.id).state == "starting"
  end
end
