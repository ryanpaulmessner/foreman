defmodule Foreman.SessionSnoozeTest do
  @moduledoc "Session subjects on the shared snooze table and machine (sessions-polish decision 6)."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, Requests, Snoozes}

  @now ~U[2026-12-03 18:00:00.000000Z]
  @until ~U[2026-12-03 19:00:00.000000Z]

  setup do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])
    :ok
  end

  defp in_state(name, state, attrs \\ []) do
    row = agent_session(Keyword.merge([name: name], attrs))
    row |> Ecto.Changeset.change(state: state) |> Repo.update!()
  end

  defp ask(session_name, kind \\ "decision", facts \\ nil) do
    {:ok, request} =
      Requests.ask({"sample", "s-1"}, kind, %{
        "actor" => "pi",
        "session" => session_name,
        "facts" => facts || Foreman.DecisionFacts.valid(%{"question" => "Ship?"})
      })

    request
  end

  for state <- ["working", "idle", "starting"] do
    test "a #{state} session can be snoozed and keeps its own state" do
      row = in_state("s-#{unquote(state)}", unquote(state))
      assert {:ok, snooze} = Snoozes.put("session", row.id, @until, now: @now)
      assert %{state: "snoozed", subject_type: "session", until: @until} = snooze
      assert AgentSessions.get(row.id).state == unquote(state)
      assert Snoozes.session_until(row.id) == @until
    end
  end

  test "a Done session (idle with an unseen finish) can be snoozed" do
    row = in_state("done", "idle")
    row |> Ecto.Changeset.change(finished_at: row.state_at) |> Repo.update!()
    assert {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)
  end

  for state <- ["waiting.question", "waiting.permission", "waiting.usage_limit"] do
    test "a session in #{state} cannot be snoozed" do
      row = in_state("w", unquote(state))
      assert {:error, :not_pending} = Snoozes.put("session", row.id, @until, now: @now)
      assert Snoozes.open("session", row.id) == nil
    end
  end

  test "a working session with an open card waits on Ryan and cannot be snoozed" do
    row = in_state("carded", "working")
    request = ask("carded")
    assert Requests.get(request.id).agent_session_id == row.id
    # The card moved it to waiting; force the label-only case: open card, working state.
    row |> Ecto.Changeset.change(state: "working") |> Repo.update!()
    assert {:error, :not_pending} = Snoozes.put("session", row.id, @until, now: @now)
  end

  test "an ended session cannot be snoozed" do
    row = agent_session(name: "gone", ended_at: DateTime.add(@now, -60))
    assert {:error, :not_pending} = Snoozes.put("session", row.id, @until, now: @now)
  end

  test "the clock wakes a session snooze at its time, not before" do
    row = in_state("timed", "working")
    {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)
    Snoozes.reconcile(now: DateTime.add(@until, -1))
    assert Snoozes.open("session", row.id)
    Snoozes.reconcile(now: @until)
    assert Snoozes.open("session", row.id) == nil
    assert [%{state: "woke", woke_reason: "time"}] = Repo.all(Foreman.SnoozeRecord)
  end

  test "Wake wakes a session by hand" do
    row = in_state("by-hand", "idle")
    {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)

    assert {:ok, %{state: "woke", woke_reason: "by_hand"}} =
             Snoozes.wake("session", row.id, :wake, now: @now)

    assert Snoozes.session_until(row.id) == nil
  end

  test "a card from the session wakes its snooze in the step that opens the card" do
    row = in_state("asker", "working")
    {:ok, snooze} = Snoozes.put("session", row.id, @until, now: @now)
    request = ask("asker")
    assert Requests.get(request.id).agent_session_id == row.id
    assert AgentSessions.get(row.id).state == "waiting.question"

    assert %{state: "woke", woke_reason: "early"} =
             Repo.get!(Foreman.SnoozeRecord, snooze.id)

    # The card itself is not snoozed: it reaches Needs you and its notification as today.
    assert Enum.any?(Requests.pending_visible(), &(&1.id == request.id))
  end

  test "a usage-limit card wakes its session early" do
    row = in_state("limited", "idle")
    {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)
    # The request path calls card_opened inside the card's transaction.
    request =
      Repo.insert!(%Requests.Request{
        repo_key: "sample",
        bead_id: "s-1",
        kind: "session_waiting",
        actor: "pi",
        state: "pending",
        agent_session_id: row.id,
        facts: %{"reason" => "usage_limit"}
      })

    {:ok, :ok} = Repo.transaction(fn -> AgentSessions.card_opened(request) end)
    assert AgentSessions.get(row.id).state == "waiting.usage_limit"
    assert Snoozes.open("session", row.id) == nil
  end

  for event <- [:asked, :permission_prompt, :usage_limit] do
    test "the lifecycle step #{event} wakes a snoozed session in the same transaction" do
      row = in_state("fired-#{unquote(event)}", "working")
      {:ok, snooze} = Snoozes.put("session", row.id, @until, now: @now)

      assert {:error, :rolled_back} =
               Repo.transaction(fn ->
                 {:ok, _, _} = AgentSessions.fire(row.id, unquote(event))
                 assert Snoozes.open("session", row.id) == nil
                 Repo.rollback(:rolled_back)
               end)

      assert Snoozes.open("session", row.id).id == snooze.id
      {:ok, _, _} = AgentSessions.fire(row.id, unquote(event))
      assert %{woke_reason: "early"} = Repo.get!(Foreman.SnoozeRecord, snooze.id)
    end
  end

  test "a session that ends closes its snooze without a wake" do
    row = in_state("ending", "idle")
    {:ok, snooze} = Snoozes.put("session", row.id, @until, now: @now)
    AgentSessions.end_session(row)
    assert %{state: "ended", woke_at: nil} = Repo.get!(Foreman.SnoozeRecord, snooze.id)
  end

  test "a session stopped from the board closes its snooze" do
    row = in_state("parking", "idle", kind: "main_coordinator", harness: "claude")
    {:ok, snooze} = Snoozes.put("session", row.id, @until, now: @now)
    {:ok, _, _} = AgentSessions.fire(row.id, :stop)
    assert %{state: "ended"} = Repo.get!(Foreman.SnoozeRecord, snooze.id)
  end

  test "a session that finished while snoozed is Done when it wakes" do
    row = in_state("finisher", "working")
    {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)
    finish = DateTime.add(@now, 60)

    row
    |> Ecto.Changeset.change(state: "idle", state_at: finish, finished_at: finish)
    |> Repo.update!()

    snoozed = AgentSessions.get(row.id) |> AgentSessions.label_facts()
    assert ForemanWeb.SessionState.view(snoozed).label == "Idle"
    {:ok, _} = Snoozes.wake("session", row.id)
    woke = AgentSessions.get(row.id) |> AgentSessions.label_facts()
    assert ForemanWeb.SessionState.view(woke).label == "Done"
  end

  test "board startup keeps session snoozes and wakes only the overdue ones" do
    due = in_state("due", "working")
    later = in_state("later", "idle")
    {:ok, _} = Snoozes.put("session", due.id, @until, now: @now)
    {:ok, _} = Snoozes.put("session", later.id, DateTime.add(@until, 3600), now: @now)
    clock = start_supervised!({Agent, fn -> DateTime.add(@until, 60) end})
    runtime = start_supervised!({Foreman.Runtime, now: fn -> Agent.get(clock, & &1) end})
    _ = :sys.get_state(runtime)
    assert Snoozes.open("session", due.id) == nil
    assert Snoozes.open("session", later.id)
  end

  test "the board tick also closes a snooze whose session waits or ended while it was down" do
    waiting = in_state("down-waiting", "working")
    ended = in_state("down-ended", "idle")
    {:ok, w} = Snoozes.put("session", waiting.id, @until, now: @now)
    {:ok, e} = Snoozes.put("session", ended.id, @until, now: @now)
    # Writes that skip the lifecycle hook, as an older board would have made them.
    waiting |> Ecto.Changeset.change(state: "waiting.permission") |> Repo.update!()
    ended |> Ecto.Changeset.change(state: "ended", ended_at: @now) |> Repo.update!()
    Snoozes.reconcile(now: @now)
    assert %{state: "woke", woke_reason: "early"} = Repo.get!(Foreman.SnoozeRecord, w.id)
    assert %{state: "ended"} = Repo.get!(Foreman.SnoozeRecord, e.id)
  end

  test "a permission prompt seen by the monitor wakes the snooze in the same tick" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "prompted",
        kind: "build",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    history =
      monitor_tick(
        %{},
        "⠋ Example",
        "1",
        File.read!("test/fixtures/session_status/idle_after_turn.txt")
      )

    assert AgentSessions.get(row.id).state == "working"
    {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)

    monitor_tick(
      history,
      "✳ Example",
      "2",
      File.read!("test/fixtures/session_status/bash_permission.txt")
    )

    assert AgentSessions.get(row.id).state == "waiting.permission"
    assert [%{state: "woke", woke_reason: "early"}] = Repo.all(Foreman.SnoozeRecord)
  end

  test "the early wake in the monitor tick adds no write to the session row" do
    screen = File.read!("test/fixtures/session_status/idle_after_turn.txt")
    prompt = File.read!("test/fixtures/session_status/bash_permission.txt")

    session_updates = fn snooze? ->
      Repo.delete_all(Foreman.SnoozeRecord)
      Repo.delete_all(Foreman.Requests.Request)
      Repo.delete_all(Foreman.AgentSession)

      {:ok, row} =
        AgentSessions.create(%{
          name: "counted",
          kind: "build",
          harness: "claude",
          tmux_server: "default",
          pane_id: "%1",
          last_seen_at: @now
        })

      history = monitor_tick(%{}, "⠋ Example", "1", screen)
      if snooze?, do: {:ok, _} = Snoozes.put("session", row.id, @until, now: @now)
      parent = self()
      ref = make_ref()

      :telemetry.attach(
        "count-#{inspect(ref)}",
        [:foreman, :repo, :query],
        fn _, _, %{query: query}, _ ->
          if query =~ ~r/^UPDATE "agent_sessions"/, do: send(parent, {ref, :update})
        end,
        nil
      )

      monitor_tick(history, "✳ Example", "2", prompt)
      :telemetry.detach("count-#{inspect(ref)}")
      assert AgentSessions.get(row.id).state == "waiting.permission"
      assert Snoozes.open("session", row.id) == nil
      count(ref, 0)
    end

    with_snooze = session_updates.(true)
    assert with_snooze >= 1
    assert with_snooze == session_updates.(false)
  end

  defp count(ref, n) do
    receive do
      {^ref, :update} -> count(ref, n + 1)
    after
      0 -> n
    end
  end

  defp monitor_tick(history, title, mark, screen) do
    runner = fn _, args, _ ->
      cond do
        "list-panes" in args ->
          {"%1\t@1\twork\tclaude\t1\t\t\t#{mark}\t1\t0\t0,0\t#{title}\tclaude\t1234\n", 0}

        "capture-pane" in args ->
          {screen, 0}

        true ->
          {"", 0}
      end
    end

    Foreman.Sessions.reconcile(history, runner: runner, now: @now)
  end
end
