defmodule Foreman.SessionFinishMonitorTest do
  use Foreman.DataCase, async: false
  alias Foreman.{AgentSessions, Sessions}

  @now ~U[2026-12-03 20:00:00.000000Z]

  test "an unseen working turn records its finish on the second idle tick" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "finished",
        kind: "build",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    history = tick(%{}, "⠋ Example", "1", @now)
    assert AgentSessions.get(row.id).state == "working"
    history = tick(history, "✳ Example", "2", DateTime.add(@now, 3))
    assert Map.get(AgentSessions.get(row.id), :finished_at) == nil
    tick(history, "✳ Example", "2", DateTime.add(@now, 6))
    assert AgentSessions.get(row.id).state == "idle"
    assert Map.get(AgentSessions.get(row.id), :finished_at) == DateTime.add(@now, 6)
  end

  test "resume loading does not finish, even after the monitor loses its history" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "finished",
        kind: "build",
        harness: "claude",
        conversation_id: Ecto.UUID.generate(),
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    old_finish = DateTime.add(@now, -60)
    row = row |> Ecto.Changeset.change(finished_at: old_finish) |> Repo.update!()
    {:ok, row, _} = AgentSessions.fire(row, :stop, at: @now)
    {:ok, row, _} = AgentSessions.fire(row, :resume, at: @now, data: %{resumable: true})
    tick(%{}, "⠋ Example", "1", @now)
    history = tick(%{}, "✳ Example", "2", DateTime.add(@now, 3))
    history = tick(history, "✳ Example", "2", DateTime.add(@now, 6))
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).finished_at == old_finish

    assert ForemanWeb.SessionState.view(AgentSessions.label_facts(AgentSessions.get(row.id))).label ==
             "Idle"

    history = tick(history, "⠋ Example", "3", DateTime.add(@now, 9))
    history = tick(history, "✳ Example", "4", DateTime.add(@now, 12))
    tick(history, "✳ Example", "4", DateTime.add(@now, 15))
    assert AgentSessions.get(row.id).finished_at == DateTime.add(@now, 15)
  end

  test "a launch with a task records its first idle even if the first poll misses Working" do
    {:ok, row} =
      AgentSessions.create(
        %{
          name: "finished",
          kind: "build",
          harness: "claude",
          tmux_server: "default",
          pane_id: "%1",
          last_seen_at: @now
        },
        :launch
      )

    history = tick(%{}, "✳ Example", "1", @now)
    tick(history, "✳ Example", "1", DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).finished_at == DateTime.add(@now, 3)
  end

  test "dispatch arms a registered build for its first task finish" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "finished",
        kind: "build",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1"
      })

    AgentSessions.record_dispatch({"finish-test", "f-1"}, %{
      "session" => "finished",
      "harness" => "claude",
      "window" => "%1"
    })

    history = tick(%{}, "✳ Example", "1", @now)
    tick(history, "✳ Example", "1", DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).finished_at == DateTime.add(@now, 3)
  end

  test "waiting on a question to idle without work keeps the old finish" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "finished",
        kind: "build",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    old_finish = DateTime.add(@now, -60)

    row
    |> Ecto.Changeset.change(
      state: "waiting.question",
      finished_at: old_finish,
      finish_phase: "launching"
    )
    |> Repo.update!()

    history = tick(%{}, "✳ Example", "1", @now)
    tick(history, "✳ Example", "1", DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).finished_at == old_finish
  end

  test "a finish in front writes seen and finished together, including a second turn" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "finished",
        kind: "build",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    owner = self()
    handler = "finish-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "UPDATE \"agent_sessions\"") and
             String.contains?(meta.query, "finished_at"),
           do: send(owner, {:finish_write, meta.query})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    history = tick(%{}, "⠋ Example", "1", @now, true)
    history = tick(history, "✳ Example", "2", DateTime.add(@now, 3), true)
    history = tick(history, "✳ Example", "2", DateTime.add(@now, 6), true)
    assert_receive {:finish_write, query}
    assert query =~ "seen_at"
    assert AgentSessions.get(row.id).seen_at == DateTime.add(@now, 6)

    history = tick(history, "⠋ Example", "3", DateTime.add(@now, 9), true)
    history = tick(history, "✳ Example", "4", DateTime.add(@now, 12), true)
    tick(history, "✳ Example", "4", DateTime.add(@now, 15), true)
    assert_receive {:finish_write, query}
    assert query =~ "seen_at"
    assert AgentSessions.get(row.id).seen_at == DateTime.add(@now, 15)
  end

  defp tick(history, title, mark, now, focused \\ false) do
    runner = fn _, args, _ ->
      cond do
        "list-panes" in args ->
          {"%1\t@1\twork\tfinished\t1\t\t\t#{mark}\t1\t0\t0,0\t#{title}\tclaude\n", 0}

        "list-clients" in args ->
          {if(focused, do: "tty1\t%1\tattached,focused,UTF-8\t1\t1796328000\n", else: ""), 0}

        "capture-pane" in args ->
          {File.read!("test/fixtures/session_status/idle_after_turn.txt"), 0}

        true ->
          {"", 0}
      end
    end

    Sessions.reconcile(history, runner: runner, now: now)
  end
end
