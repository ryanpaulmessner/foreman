defmodule Foreman.CardQuestionQueueTest do
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{CardMessages, QueuedNotes, Requests}

  @now ~U[2026-12-04 12:00:00.000000Z]

  setup do
    Foreman.Beads.Projection.replace(
      "sample",
      Jason.encode!(%{id: "s-1", title: "Ticket", issue_type: "task", status: "open"})
    )

    target =
      agent_session(name: "build", pane_id: "%42")
      |> Ecto.Changeset.change(state: "working", state_at: @now)
      |> Repo.update!()

    {:ok, request} =
      Requests.ask({"sample", "s-1"}, "decision", %{
        "actor" => "pi",
        "session" => "build",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => "Which?"})
      })

    request = asked_by(request, target)

    target =
      Foreman.AgentSessions.get(target.id)
      |> Ecto.Changeset.change(state: "working", state_at: @now)
      |> Repo.update!()

    %{request: request, target: target}
  end

  test "only one question may wait on a card", %{request: request} do
    assert {:ok, _} = CardMessages.ask(request.id, "First?")
    assert {:error, :question_waiting} = CardMessages.ask(request.id, "Second?")
  end

  test "after idle the question is typed once and added to the thread", %{
    request: request,
    target: target
  } do
    {:ok, note} = CardMessages.ask(request.id, "Why?")
    owner = self()

    opts = [
      now: @now,
      ready: fn _, _ -> :ok end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn _, text, _ ->
        send(owner, {:typed, text})
        :entered
      end
    ]

    QueuedNotes.run(opts)
    refute_receive {:typed, _}
    target |> Ecto.Changeset.change(state: "idle") |> Repo.update!()
    QueuedNotes.run(opts)
    assert_receive {:typed, text}
    assert text == note.text
    assert [%{author: "ryan", body: "Why?"}] = CardMessages.list(request.id)
    QueuedNotes.run(opts)
    refute_receive {:typed, _}
    assert length(CardMessages.list(request.id)) == 1
  end

  test "closing the card cancels the waiting question and records why", %{request: request} do
    {:ok, note} = CardMessages.ask(request.id, "Why?")
    assert {:ok, _} = Requests.withdraw_from_card(request.id, "Finished")
    assert %{state: "cancelled", reason: "card_closed"} = QueuedNotes.get(note.id)
    assert [%{body: "Not sent: the card was answered first."}] = CardMessages.list(request.id)
  end

  test "a worker restart retains a waiting question and sends it once", %{
    request: request,
    target: target
  } do
    {:ok, note} = CardMessages.ask(request.id, "Why?")
    start_supervised!({Foreman.QueuedNoteMonitor, interval: :timer.hours(1), now: @now})
    assert QueuedNotes.get(note.id).state == "waiting"
    target |> Ecto.Changeset.change(state: "idle") |> Repo.update!()
    owner = self()

    opts = [
      now: @now,
      ready: fn _, _ -> :ok end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn _, _, _ ->
        send(owner, :typed)
        :entered
      end
    ]

    QueuedNotes.run(opts)
    QueuedNotes.run(opts)
    assert_receive :typed
    refute_receive :typed
    assert [%{body: "Why?"}] = CardMessages.list(request.id)
  end

  test "cancelling returns the text without typing", %{request: request, target: target} do
    {:ok, note} = CardMessages.ask(request.id, "Why?")
    assert {:ok, "Why?"} = CardMessages.cancel_question(request.id, note.id)
    assert QueuedNotes.get(note.id).state == "cancelled"
    target |> Ecto.Changeset.change(state: "idle") |> Repo.update!()

    QueuedNotes.run(
      ready: fn _, _ -> :ok end,
      type: fn _, _, _ -> flunk("cancelled question typed") end
    )

    assert CardMessages.list(request.id) == []
  end

  test "Cancel restores multiline question text exactly", %{request: request} do
    text = "First line\nSecond line  "
    {:ok, note} = CardMessages.ask(request.id, text)
    assert {:ok, ^text} = CardMessages.cancel_question(request.id, note.id)
  end

  test "answering cancels a waiting question without typing", %{request: request} do
    {:ok, note} = CardMessages.ask(request.id, "Why?")
    assert {:ok, _} = Requests.resolve(request.id, :answer, %{"answer" => "A"})
    assert QueuedNotes.get(note.id).state == "cancelled"
    assert [%{body: "Not sent: the card was answered first."}] = CardMessages.list(request.id)
  end

  test "a busy Ask waits durably without typing or adding a sent question", %{request: request} do
    assert {:ok, note} = CardMessages.ask(request.id, "Why?", now: @now)
    assert %{kind: "card_question", state: "waiting", hold_until: nil} = QueuedNotes.get(note.id)
    assert note.text == "[card question #{request.id}] Why?"
    assert CardMessages.list(request.id) == []
    assert Requests.get(request.id).state == "pending"
  end
end
