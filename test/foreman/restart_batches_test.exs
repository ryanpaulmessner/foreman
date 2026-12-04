defmodule Foreman.RestartBatchesTest do
  @moduledoc "The stored restart batch: default checks, one open batch, Dismiss and the 24 h close."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, RestartBatch, RestartBatchRecord, RestartBatches, RestartBatchRow}

  @now ~U[2026-12-03 12:00:00.000000Z]

  setup do
    dir = Path.join(System.tmp_dir!(), "restart-batches-#{System.unique_integer([:positive])}")
    worktree = Path.join(dir, "wt")
    File.mkdir_p!(worktree)
    Application.put_env(:foreman, :pi_sessions_dir, Path.join(dir, "sessions"))

    on_exit(fn ->
      Application.delete_env(:foreman, :pi_sessions_dir)
      File.rm_rf!(dir)
    end)

    %{worktree: worktree, sessions: Path.join(dir, "sessions")}
  end

  defp pi_file(c, id) do
    project = "--" <> (c.worktree |> String.trim_leading("/") |> String.replace("/", "-")) <> "--"
    path = Path.join([c.sessions, project, "2026_#{id}.jsonl"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "")
  end

  defp claude(name, attrs \\ %{}),
    do:
      agent_session(
        Map.merge(%{name: name, harness: "claude", conversation_id: "conv-#{name}"}, attrs)
      )

  # Ends rows as the restart step does and records them in one batch.
  defp restart(rows, at \\ @now) do
    {:ok, batch} = RestartBatches.restart(rows, "default", at)
    batch
  end

  defp by_name(batch),
    do: batch |> RestartBatches.rows() |> Map.new(&{&1.session.name, &1})

  test "default checks follow the spec", c do
    ok = claude("main", %{kind: "main_coordinator"})

    idle = claude("idle", %{kind: "epic_coordinator"})
    {:ok, _, _} = AgentSessions.fire(idle, :output_changed, at: DateTime.add(@now, -3 * 86400))
    {:ok, idle, _} = AgentSessions.fire(idle, :quiet, at: DateTime.add(@now, -2 * 86400))

    recent = claude("recent", %{kind: "epic_coordinator"})
    {:ok, _, _} = AgentSessions.fire(recent, :output_changed, at: DateTime.add(@now, -7200))
    {:ok, recent, _} = AgentSessions.fire(recent, :quiet, at: DateTime.add(@now, -3600))

    paid =
      agent_session(
        name: "paid",
        harness: "pi",
        model: "anthropic/claude-opus-5-5",
        conversation_id: "p1",
        workdir: c.worktree
      )

    pi_file(c, "p1")

    cheap =
      agent_session(
        name: "cheap",
        harness: "pi",
        model: "openai-codex/gpt-6-astra",
        conversation_id: "p2",
        workdir: c.worktree
      )

    pi_file(c, "p2")
    none = claude("none", %{conversation_id: nil})
    gone = agent_session(name: "gone", harness: "pi", conversation_id: "p3", workdir: "/nope")

    rows = by_name(restart([ok, idle, recent, paid, cheap, none, gone]))

    assert %{checked: true, result: "waiting", reason: nil} = rows["main"]
    assert %{checked: false, result: "waiting", reason: "idle"} = rows["idle"]
    assert %{checked: true, reason: nil} = rows["recent"]
    assert %{checked: false, result: "waiting", reason: "paid_model"} = rows["paid"]
    assert %{checked: true, reason: nil} = rows["cheap"]

    assert %{
             checked: false,
             result: "not_resumed",
             reason: "The board has no conversation id for it."
           } =
             rows["none"]

    assert %{checked: false, result: "not_resumed", reason: "The worktree was removed."} =
             rows["gone"]

    assert rows["idle"].session.ended_from == "idle"
    assert rows["main"].session.end_reason == "restart"
  end

  test "the batch and its checks are stored: a fresh read shows the same banner" do
    a = claude("a")
    b = claude("b")
    batch = restart([a, b])
    assert {:ok, _} = RestartBatches.check(batch.id, b.id, false)

    # A board restart reads everything back from Postgres.
    current = RestartBatches.current(now: @now)
    assert current.id == batch.id
    assert current.state == "offered"
    assert Enum.map(current.rows, &{&1.session.name, &1.checked}) == [{"a", true}, {"b", false}]
  end

  test "a row that cannot resume has no checkbox to change" do
    none = claude("none", %{conversation_id: nil})
    batch = restart([none, claude("a")])
    assert {:error, _} = RestartBatches.check(batch.id, none.id, true)
    refute Enum.find(RestartBatches.rows(batch), &(&1.session.id == none.id)).checked
  end

  test "a second restart while offered joins the open batch; at most one batch is open" do
    first = restart([claude("a"), claude("b")])
    later = DateTime.add(@now, 600)
    second = restart([claude("c")], later)

    assert second.id == first.id
    assert length(RestartBatches.rows(second)) == 3
    assert second.restarted_at == later

    assert_raise Ecto.ConstraintError, fn ->
      Repo.insert!(%RestartBatchRecord{
        state: "offered",
        restarted_at: @now,
        tmux_socket: "default"
      })
    end
  end

  test "a restart after the batch is done closes it as interrupted and offers a new one" do
    first = restart([claude("a"), claude("b")])
    Repo.update_all(RestartBatchRecord, set: [state: "done"])
    second = restart([claude("c"), claude("d")], DateTime.add(@now, 60))

    assert second.id != first.id
    assert Repo.get!(RestartBatchRecord, first.id).state == "interrupted"
    assert second.state == "offered"
    assert Enum.map(RestartBatches.rows(second), & &1.session.name) == ["c", "d"]
  end

  test "Dismiss closes the banner; the sessions stay ended with their own Resume" do
    a = claude("a")
    batch = restart([a, claude("b")])
    assert {:ok, %{state: "dismissed"}} = RestartBatches.dismiss(batch.id)
    assert RestartBatches.current(now: @now) == nil
    assert AgentSessions.allowed?(AgentSessions.get(a.id), :resume)
    assert {:error, _} = RestartBatches.dismiss(batch.id)
  end

  test "an unused batch closes after 24 h (fake clock)" do
    batch = restart([claude("a"), claude("b")])
    assert RestartBatches.current(now: DateTime.add(@now, 86_399)).id == batch.id
    assert RestartBatches.current(now: DateTime.add(@now, 86_400)) == nil
    assert Repo.get!(RestartBatchRecord, batch.id).state == "expired"
  end

  test "rows list coordinators first, then builds" do
    build = agent_session(name: "a-build", conversation_id: nil)
    epic = claude("b-epic", %{kind: "epic_coordinator"})
    main = claude("c-main", %{kind: "main_coordinator"})
    batch = restart([build, epic, main])

    assert Enum.map(RestartBatches.rows(batch), & &1.session.name) == [
             "c-main",
             "b-epic",
             "a-build"
           ]
  end

  describe "machines" do
    test "batch: one test per row of the state table" do
      day = %{restarted_at: @now, now: DateTime.add(@now, 86_400)}
      early = %{restarted_at: @now, now: DateTime.add(@now, 60)}

      assert RestartBatch.step(:none, :restart, %{}) == {:offered, [create: :batch, add: :rows]}
      assert RestartBatch.step(:offered, :restart, %{}) == {:offered, [add: :rows]}
      assert RestartBatch.step(:offered, :resume, %{checked: 2}) == {:resuming, [start: :rows]}
      # Nothing starts without a press, and a press with nothing checked starts nothing.
      assert {:error, _} = RestartBatch.step(:offered, :resume, %{checked: 0})
      assert {:error, _} = RestartBatch.step(:offered, :resume, %{})

      for state <- [:none, :resuming, :done, :dismissed, :expired, :interrupted],
          do: assert({:error, _} = RestartBatch.step(state, :resume, %{checked: 1}))

      assert RestartBatch.step(:offered, :dismiss, %{}) == {:dismissed, []}
      assert RestartBatch.step(:offered, :expire, day) == {:expired, []}
      assert RestartBatch.step(:offered, :expire, early) == {:offered, []}
      assert RestartBatch.step(:offered, :check, %{}) == {:offered, [write: :check]}

      for state <- [:resuming, :done],
          do: assert(RestartBatch.step(state, :restart, %{}) == {:interrupted, [offer: :batch]})

      assert RestartBatch.step(:resuming, :row_finished, %{rows_left: true}) ==
               {:resuming, [start: :next]}

      assert RestartBatch.step(:resuming, :row_finished, %{rows_left: false}) == {:done, []}
      assert RestartBatch.step(:resuming, :board_started, %{}) == {:resuming, [start: :next]}
      assert RestartBatch.step(:done, :dismiss, %{}) == {:dismissed, []}
      assert RestartBatch.step(:done, :expire, day) == {:dismissed, []}

      for state <- [:dismissed, :expired, :interrupted] do
        assert {:error, _} = RestartBatch.step(state, :dismiss, %{})
        assert {:error, _} = RestartBatch.step(state, :check, %{})
      end

      assert {:error, _} = RestartBatch.step(:resuming, :check, %{})
    end

    test "row: a session that can resume waits; one that cannot is not resumed" do
      assert RestartBatchRow.step(:none, :offer, %{resumable: true}) ==
               {:waiting, [write: :row]}

      assert RestartBatchRow.step(:none, :offer, %{resumable: false}) ==
               {:not_resumed, [write: :row]}

      assert RestartBatchRow.step(:waiting, :check, %{}) == {:waiting, [write: :check]}
      assert {:error, _} = RestartBatchRow.step(:not_resumed, :check, %{})
      assert RestartBatchRow.step(:waiting, :start, %{}) == {:starting, []}
      assert RestartBatchRow.step(:waiting, :already_running, %{}) == {:skipped, []}
      assert RestartBatchRow.step(:starting, :live, %{}) == {:resumed, []}
      assert RestartBatchRow.step(:starting, :failed, %{}) == {:not_resumed, []}
      assert RestartBatchRow.step(:starting, :timeout, %{}) == {:unconfirmed, []}
      assert RestartBatchRow.step(:starting, :pin_unconfirmed, %{}) == {:unconfirmed, []}

      # A row never goes back to waiting, so it starts at most one time.
      for state <- [:starting, :resumed, :not_resumed, :unconfirmed, :skipped] do
        assert {:error, _} = RestartBatchRow.step(state, :start, %{})

        for event <- [:offer, :already_running, :live, :failed, :timeout, :pin_unconfirmed] do
          {next, _} = RestartBatchRow.step(state, event, %{resumable: true})
          refute next == :waiting
        end
      end

      # A waiting row cannot finish without starting, except as skipped.
      for event <- [:live, :failed, :timeout, :pin_unconfirmed],
          do: assert(RestartBatchRow.step(:waiting, event, %{}) == {:waiting, []})
    end
  end
end
