defmodule Foreman.SessionMessageQueueTest do
  @moduledoc "Send message on the session page goes through the message queue (fm-jsa.5)."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, QueuedNotes, SessionMessages}

  @now ~U[2026-12-04 12:00:00.000000Z]

  setup do
    target =
      agent_session(name: "build", pane_id: "%42")
      |> Ecto.Changeset.change(state: "working", state_at: @now)
      |> Repo.update!()

    %{target: target}
  end

  defp opts(ready \\ fn _, _ -> :ok end) do
    owner = self()

    [
      now: @now,
      ready: ready,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn source, text, _ ->
        send(owner, {:typed, source.target, text})
        :entered
      end
    ]
  end

  defp set_state(target, state),
    do: target |> Ecto.Changeset.change(state: state, state_at: @now) |> Repo.update!()

  test "a message to a working session waits, then is typed one time when it is idle", %{
    target: target
  } do
    assert {:ok, note} = SessionMessages.send(target, "Check the build")

    assert %{kind: "message", state: "waiting", hold_until: nil, sender_id: nil} =
             QueuedNotes.get(note.id)

    QueuedNotes.run(opts())
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(note.id).state == "waiting"

    set_state(target, "idle")
    QueuedNotes.run(opts())
    assert_receive {:typed, "%42", "Check the build"}
    assert QueuedNotes.get(note.id).state == "entered"

    QueuedNotes.run(opts())
    refute_receive {:typed, _, _}
  end

  test "a draft in the prompt box holds the message until the box is empty", %{target: target} do
    set_state(target, "idle")
    {:ok, note} = SessionMessages.send(target, "Check the build")
    QueuedNotes.run(opts(fn _, _ -> {:error, :prompt_busy} end))
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(note.id).state == "waiting"

    QueuedNotes.run(opts())
    assert_receive {:typed, "%42", "Check the build"}
  end

  test "a permission dialog gets no keystroke", %{target: target} do
    {:ok, target, _} = AgentSessions.fire(target, :permission_prompt)
    {:ok, note} = SessionMessages.send(target, "Check the build")
    QueuedNotes.run(opts())
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(note.id).state == "waiting"
  end

  test "Cancel returns the text and nothing is typed", %{target: target} do
    {:ok, note} = SessionMessages.send(target, "Check the build ")
    assert {:ok, "Check the build "} = SessionMessages.cancel(target.id, note.id)
    assert %{state: "cancelled"} = QueuedNotes.get(note.id)

    set_state(target, "idle")
    QueuedNotes.run(opts())
    refute_receive {:typed, _, _}
    assert {:error, :not_found} = SessionMessages.cancel(target.id, note.id)
  end

  test "Cancel refuses a message of another session", %{target: target} do
    other = agent_session(name: "other", pane_id: "%43")
    {:ok, note} = SessionMessages.send(target, "Check the build")
    assert {:error, :not_found} = SessionMessages.cancel(other.id, note.id)
    assert QueuedNotes.get(note.id).state == "waiting"
  end

  test "one waiting message per session", %{target: target} do
    {:ok, first} = SessionMessages.send(target, "First")
    assert {:error, :message_waiting} = SessionMessages.send(target, "Second")
    {:ok, _} = SessionMessages.cancel(target.id, first.id)
    assert {:ok, _} = SessionMessages.send(target, "Second")

    other = agent_session(name: "other", pane_id: "%43")
    assert {:ok, _} = SessionMessages.send(other, "Third")
  end

  test "the session ending closes the message as session ended", %{target: target} do
    {:ok, note} = SessionMessages.send(target, "Check the build")
    AgentSessions.end_session(target)
    QueuedNotes.run(opts())
    refute_receive {:typed, _, _}
    assert QueuedNotes.get(note.id).state == "session_ended"
  end

  test "an ended session refuses a new message", %{target: target} do
    target = AgentSessions.end_session(target)
    assert {:error, _} = SessionMessages.send(target, "Check the build")
    assert SessionMessages.latest(target.id) == nil
  end

  test "an empty message is refused", %{target: target} do
    assert {:error, :answer_required} = SessionMessages.send(target, "  ")
  end

  test "latest returns the newest message to the session", %{target: target} do
    {:ok, first} = SessionMessages.send(target, "First")
    {:ok, _} = SessionMessages.cancel(target.id, first.id)
    {:ok, second} = SessionMessages.send(target, "Second")
    assert SessionMessages.latest(target.id).id == second.id
  end
end
