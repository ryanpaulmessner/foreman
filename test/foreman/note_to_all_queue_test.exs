defmodule Foreman.NoteToAllQueueTest do
  @moduledoc "A note to all coordinators is one queue message per target, held 10 min (fm-jsa.6)."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, CoordinatorNote, QueuedNotes}

  @now ~U[2026-12-04 12:00:00.000000Z]

  setup do
    rows =
      for {name, pane, state} <- [
            {"coord-idle", "%1", "idle"},
            {"coord-busy", "%2", "working"},
            {"source", "%3", "idle"}
          ],
          into: %{} do
        row =
          agent_session(name: name, kind: "epic_coordinator", harness: "claude", pane_id: pane)
          |> Ecto.Changeset.change(state: state, state_at: @now)
          |> Repo.update!()

        {name, row}
      end

    ended =
      agent_session(name: "coord-ended", kind: "epic_coordinator", pane_id: "%4")
      |> AgentSessions.end_session()

    %{rows: Map.put(rows, "coord-ended", ended)}
  end

  defp opts(now) do
    owner = self()

    [
      now: now,
      ready: fn _, _ -> :ok end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn source, text, _ ->
        send(owner, {:typed, source.target, text})
        :entered
      end
    ]
  end

  defp set_state(row, state),
    do: row |> Ecto.Changeset.change(state: state, state_at: @now) |> Repo.update!()

  defp ids(result), do: Enum.map(result.targets, & &1.note_id)
  defp states(result), do: Map.new(result.targets, &{&1.name, &1.state})

  defp note_for(result, name),
    do: QueuedNotes.get(Enum.find(result.targets, &(&1.name == name)).note_id)

  test "each target gets one note_to_all message held 10 min; the sender is not a target" do
    assert {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))

    assert states(result) == %{
             "coord-idle" => "sent",
             "coord-busy" => "waiting",
             "coord-ended" => "ended"
           }

    assert_receive {:typed, "%1", "[foreman note from source] Check reports"}
    refute_receive {:typed, _, _}

    busy = note_for(result, "coord-busy")
    assert busy.kind == "note_to_all"
    assert busy.state == "waiting"
    assert busy.hold_until == DateTime.add(@now, 600, :second)
    assert busy.sender_id == AgentSessions.live_by_name("source").id
    assert %{kind: "note_to_all", state: "session_ended"} = note_for(result, "coord-ended")
  end

  test "a busy coordinator gets the note one time when it becomes idle inside 10 min", %{
    rows: rows
  } do
    {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    assert_receive {:typed, "%1", _}

    QueuedNotes.run(opts(DateTime.add(@now, 300, :second)))
    refute_receive {:typed, _, _}

    set_state(rows["coord-busy"], "idle")
    QueuedNotes.run(opts(DateTime.add(@now, 599, :second)))
    assert_receive {:typed, "%2", "[foreman note from source] Check reports"}

    QueuedNotes.run(opts(DateTime.add(@now, 700, :second)))
    refute_receive {:typed, _, _}

    assert states(CoordinatorNote.results(ids(result)))["coord-busy"] == "sent"
  end

  test "after 10 min a busy coordinator's note expires and nothing is typed later", %{
    rows: rows
  } do
    {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    assert_receive {:typed, "%1", _}

    QueuedNotes.run(opts(DateTime.add(@now, 600, :second)))
    assert note_for(result, "coord-busy").state == "expired"
    assert states(CoordinatorNote.results(ids(result)))["coord-busy"] == "expired"

    set_state(rows["coord-busy"], "idle")
    QueuedNotes.run(opts(DateTime.add(@now, 660, :second)))
    refute_receive {:typed, _, _}
    assert note_for(result, "coord-busy").state == "expired"
  end

  test "a target that ends while its note waits is listed as ended", %{rows: rows} do
    {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    AgentSessions.end_session(rows["coord-busy"])
    QueuedNotes.run(opts(DateTime.add(@now, 30, :second)))
    assert states(CoordinatorNote.results(ids(result)))["coord-busy"] == "ended"
  end

  test "the old keys stay: delivered lists the sent, skipped the ended, waiting the held" do
    {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    assert [%{name: "coord-idle", pane: "%1"}] = result.delivered
    assert [%{name: "coord-busy"}] = result.waiting
    assert [%{name: "coord-ended", reason: "session_ended"}] = result.skipped
  end

  test "a monitor tick while Send's own check types a note does not type it again" do
    parent = self()
    supervisor = start_supervised!(Task.Supervisor)

    slow_type = fn source, text, _ ->
      send(parent, {:typing, self(), source.target, text})

      receive do
        :release -> :entered
      end
    end

    task =
      Task.Supervisor.async_nolink(supervisor, fn ->
        CoordinatorNote.send(
          "claude",
          "source",
          "Check reports",
          Keyword.put(opts(@now), :type, slow_type)
        )
      end)

    assert_receive {:typing, worker, "%1", _}, 2_000
    QueuedNotes.run(opts(@now))
    refute_receive {:typed, "%1", _}
    send(worker, :release)
    assert {:ok, result} = Task.await(task)
    assert states(result)["coord-idle"] == "sent"
    QueuedNotes.run(opts(@now))
    refute_receive {:typed, "%1", _}
  end

  test "a waiting foreman send is not checked by Send's pass and settles on its own", %{
    rows: rows
  } do
    {:ok, cli} =
      QueuedNotes.enqueue(
        rows["coord-idle"],
        rows["source"],
        "cli_send",
        "[foreman from source] hi",
        60,
        now: @now
      )

    {:ok, result} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    assert_receive {:typed, "%1", "[foreman note from source] Check reports"}
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(cli.id).state == "waiting"

    # foreman send's status check settles without typing: at its 60 s hold it expires.
    assert QueuedNotes.settle(cli.id, opts(DateTime.add(@now, 30, :second))).state == "waiting"
    assert QueuedNotes.settle(cli.id, opts(DateTime.add(@now, 61, :second))).state == "expired"
    refute_receive {:typed, _, _}

    # The note's own rows settle the same way; the busy note keeps its 10 min hold.
    busy = note_for(result, "coord-busy")
    assert QueuedNotes.settle(busy.id, opts(DateTime.add(@now, 61, :second))).state == "waiting"
    assert QueuedNotes.settle(busy.id, opts(DateTime.add(@now, 600, :second))).state == "expired"
  end

  test "the immediate pass types only this note, not other waiting messages", %{rows: rows} do
    {:ok, other} = Foreman.SessionMessages.send(rows["coord-idle"], "An older message")
    {:ok, _} = CoordinatorNote.send("claude", "source", "Check reports", opts(@now))
    assert_receive {:typed, "%1", "[foreman note from source] Check reports"}
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(other.id).state == "waiting"
  end
end
