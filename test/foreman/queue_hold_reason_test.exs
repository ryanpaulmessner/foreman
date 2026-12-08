defmodule Foreman.QueueHoldReasonTest do
  @moduledoc """
  Why a waiting message is held (fm-jsa.10): the target works, or it is idle and its
  prompt has text. The card and the session page pick their waiting line from this.
  """
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{QueuedNotes, Repo}

  @now ~U[2026-12-07 12:00:00.000000Z]

  defp target(state) do
    agent_session(name: "target", pane_id: "%1")
    |> set_state(state, @now)
  end

  defp set_state(row, state, at),
    do: row |> Ecto.Changeset.change(state: state, state_at: at) |> Repo.update!()

  defp opts(at, ready, notify \\ fn _, _ -> :ok end),
    do: [
      now: at,
      ready: ready,
      type: fn _, _, _ -> :entered end,
      claim_lock: fn _, claim, _ -> claim.() end,
      notify: notify
    ]

  defp draft, do: fn _, _ -> {:error, :prompt_busy} end
  defp empty, do: fn _, _ -> :ok end

  defp reason(note),
    do:
      note.id
      |> QueuedNotes.get()
      |> Repo.preload(:coordinator, force: true)
      |> QueuedNotes.hold_reason()

  test "a held message with a working target is held because the target works" do
    {:ok, note} = QueuedNotes.enqueue(target("working"), nil, "message", "hello", :default)
    QueuedNotes.run(opts(DateTime.add(@now, 1), empty()))

    assert QueuedNotes.get(note.id).state == "waiting"
    assert reason(note) == :working
  end

  test "a held message with an idle target that has text in its prompt is held by the draft" do
    {:ok, note} = QueuedNotes.enqueue(target("idle"), nil, "card_question", "hello", :default)
    QueuedNotes.run(opts(DateTime.add(@now, 1), draft()))

    assert QueuedNotes.get(note.id).state == "waiting"
    assert reason(note) == :prompt_text
  end

  test "a waiting message no check has seen (and a row from before the fact) keeps the working reason" do
    {:ok, note} = QueuedNotes.enqueue(target("idle"), nil, "message", "hello", :default)
    assert reason(note) == :working
  end

  test "the reason follows the target: draft, then working, then sent once the box is empty" do
    target = target("idle")
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)

    QueuedNotes.run(opts(DateTime.add(@now, 1), draft()))
    assert reason(note) == :prompt_text

    # Ryan sends his draft: the session works. No queue check is needed for the line.
    working = set_state(target, "working", DateTime.add(@now, 4))
    assert reason(note) == :working
    QueuedNotes.run(opts(DateTime.add(@now, 5), draft()))
    assert reason(note) == :working

    # Idle again, with a new draft in the box: the next check sees it.
    idle = set_state(working, "idle", DateTime.add(@now, 8))
    assert reason(note) == :working
    QueuedNotes.run(opts(DateTime.add(@now, 9), draft()))
    assert reason(note) == :prompt_text

    # The box is empty: the message is typed and no longer waits.
    set_state(idle, "working", DateTime.add(@now, 12))
    |> set_state("idle", DateTime.add(@now, 14))

    QueuedNotes.run(opts(DateTime.add(@now, 15), empty()))
    assert QueuedNotes.get(note.id).state == "entered"
    assert reason(note) == :working
  end

  test "a draft that stays in the box is saved once, not on every check, and never on the session row" do
    target = target("idle")
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    test = self()
    notify = fn kind, id -> send(test, {:notified, kind, id}) end

    QueuedNotes.run(opts(DateTime.add(@now, 1), draft(), notify))
    assert_received {:notified, :sessions_changed, _}
    saved = QueuedNotes.get(note.id)

    QueuedNotes.run(opts(DateTime.add(@now, 4), draft(), notify))
    QueuedNotes.run(opts(DateTime.add(@now, 7), draft(), notify))
    refute_received {:notified, _, _}
    assert QueuedNotes.get(note.id).updated_at == saved.updated_at
    assert QueuedNotes.get(note.id).prompt_text_at == DateTime.add(@now, 1)
    assert Repo.get!(Foreman.AgentSession, target.id) == target
  end

  test "a target at a permission dialog keeps the working reason" do
    {:ok, note} =
      QueuedNotes.enqueue(target("waiting.permission"), nil, "message", "hello", :default)

    QueuedNotes.run(opts(DateTime.add(@now, 1), draft()))
    assert reason(note) == :working
  end

  test "an idle target that waits on a chat question with a draft is held by the draft" do
    {:ok, note} =
      QueuedNotes.enqueue(target("waiting.question"), nil, "message", "hello", :default)

    QueuedNotes.run(opts(DateTime.add(@now, 1), draft()))
    assert reason(note) == :prompt_text
  end

  test "the machine records a draft only for a waiting message and never moves it" do
    assert Foreman.QueuedNote.step(:waiting, :prompt_text, %{}) ==
             {:waiting, [save: :prompt_text]}

    for state <- Foreman.QueuedNote.__fsm__(:states) -- [:waiting] do
      assert Foreman.QueuedNote.step(state, :prompt_text, %{}) == {state, []}
    end
  end
end
