defmodule Foreman.MessageQueueTest do
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.QueuedNotes

  test "idle messages are claimed durably before one typing attempt" do
    target =
      agent_session(name: "target", pane_id: "%1")
      |> Ecto.Changeset.change(state: "idle")
      |> Foreman.Repo.update!()

    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    test = self()

    type = fn _source, "hello", _opts ->
      assert Foreman.Repo.get!(Foreman.QueuedNotes.Note, note.id).state == "typing"
      send(test, :typed)
      :entered
    end

    QueuedNotes.run(Keyword.put(opts(), :type, type))
    assert_receive :typed
    assert Foreman.Repo.get!(Foreman.QueuedNotes.Note, note.id).state == "entered"
    QueuedNotes.run(Keyword.put(opts(), :type, type))
    refute_receive :typed
  end

  @now ~U[2026-12-03 12:00:00.000000Z]

  defp target(state \\ "idle") do
    agent_session(name: "target", pane_id: "%1")
    |> Ecto.Changeset.change(state: state, state_at: @now)
    |> Foreman.Repo.update!()
  end

  defp opts(at \\ @now),
    do: [
      now: at,
      ready: fn _, _ -> :ok end,
      type: fn _, _, _ -> :entered end,
      claim_lock: fn _, claim, _ -> claim.() end
    ]

  test "a working observation before the deadline is retained even when the queue tick is late" do
    target = target()
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    QueuedNotes.run(opts())

    target
    |> Ecto.Changeset.change(state: "working", state_at: DateTime.add(@now, 9))
    |> Foreman.Repo.update!()

    QueuedNotes.run(opts(DateTime.add(@now, 12)))
    assert QueuedNotes.get(note.id).state == "sent_started"
  end

  test "a short working turn between queue ticks records started" do
    target = target()
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    QueuedNotes.run(opts())
    decision = %{status: :working, signal: :screen, rule_id: nil}
    activity = %{mark: "new", at: DateTime.add(@now, 1)}

    assert {:ok, working} =
             Foreman.AgentSessions.observe_status(
               target,
               decision,
               [:output_changed],
               activity,
               DateTime.add(@now, 1)
             )

    Foreman.AgentSessions.observe_status(
      working,
      %{decision | status: :idle},
      [:quiet],
      activity,
      DateTime.add(@now, 2)
    )

    assert QueuedNotes.get(note.id).state == "sent_started"
  end

  # fm-jsa.8 real run: Claude's UserPromptSubmit and Stop hooks moved the session to working
  # and back to idle in 1.3 s, between two queue ticks; the card said "did not start".
  test "a short working turn seen only by the hooks between queue ticks records started" do
    target = target()
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    QueuedNotes.run(opts())
    assert QueuedNotes.get(note.id).state == "entered"

    {:ok, working, _} = Foreman.AgentSessions.saw_output(target.id, now: DateTime.add(@now, 1))
    assert working.state == "working"

    working
    |> Ecto.Changeset.change(state: "idle", state_at: DateTime.add(@now, 2))
    |> Foreman.Repo.update!()

    QueuedNotes.run(opts(DateTime.add(@now, 12)))
    assert QueuedNotes.get(note.id).state == "sent_started"
  end

  test "worker restart never replays an entered message" do
    target = target()
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)
    QueuedNotes.run(opts())
    start_supervised!({Foreman.QueuedNoteMonitor, interval: :timer.hours(1), now: @now})
    assert QueuedNotes.get(note.id).state == "sent_not_started"
  end

  for {kind, seconds} <- [
        {"answer", nil},
        {"relaunch", nil},
        {"card_question", nil},
        {"message", nil},
        {"note_to_all", 600},
        {"cli_send", 60}
      ] do
    test "#{kind} uses its declared hold time" do
      {:ok, note} =
        QueuedNotes.enqueue(target("working"), nil, unquote(kind), "hello", :default, now: @now)

      assert note.hold_until ==
               unquote(if seconds, do: DateTime.add(@now, seconds) |> Macro.escape(), else: nil)
    end
  end

  test "CLI hold override expires without a typing attempt" do
    {:ok, note} = QueuedNotes.enqueue(target("working"), nil, "cli_send", "hello", 3, now: @now)
    QueuedNotes.run(opts(DateTime.add(@now, 3)))
    assert QueuedNotes.get(note.id).state == "expired"
    assert QueuedNotes.get(note.id).claimed_at == nil
  end

  for state <- ["working", "waiting.permission", "waiting.usage_limit", "starting"] do
    test "#{state} never claims even with an empty prompt" do
      {:ok, note} = QueuedNotes.enqueue(target(unquote(state)), nil, "message", "hello", :default)
      QueuedNotes.run(opts())
      assert QueuedNotes.get(note.id).state == "waiting"
      assert QueuedNotes.get(note.id).claimed_at == nil
    end
  end

  test "chat questions allow messages" do
    {:ok, note} =
      QueuedNotes.enqueue(target("waiting.question"), nil, "message", "hello", :default)

    QueuedNotes.run(opts())
    assert QueuedNotes.get(note.id).state == "entered"
  end

  test "a nonempty prompt stays waiting and can be cancelled" do
    {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)
    QueuedNotes.run(Keyword.put(opts(), :ready, fn _, _ -> {:error, :prompt_busy} end))
    assert QueuedNotes.get(note.id).state == "waiting"
    assert {:ok, %{state: "cancelled"}} = QueuedNotes.withdraw(note.id)
    QueuedNotes.run(opts())
    assert QueuedNotes.get(note.id).claimed_at == nil
  end

  for {result, state} <- [
        {:refused, "waiting"},
        {:not_entered, "not_entered"},
        {:failed_while_typing, "failed_while_typing"}
      ] do
    test "typing result #{result} maps without losing uncertainty" do
      {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)
      QueuedNotes.run(Keyword.put(opts(), :type, fn _, _, _ -> unquote(result) end))
      assert QueuedNotes.get(note.id).state == unquote(state)

      if unquote(result) != :refused do
        QueuedNotes.run(opts())
        assert QueuedNotes.get(note.id).state == unquote(state)
      else
        assert QueuedNotes.get(note.id).claimed_at == nil
      end
    end
  end

  test "ten seconds without a working state is sent not started" do
    {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)
    QueuedNotes.run(opts())
    QueuedNotes.run(opts(DateTime.add(@now, 10)))
    assert QueuedNotes.get(note.id).state == "sent_not_started"
  end

  test "ended targets end ordinary messages but keep legacy notes" do
    target = target() |> Foreman.AgentSessions.end_session()

    for kind <- ~w(message card_question note_to_all cli_send answer relaunch) do
      {:ok, note} = QueuedNotes.enqueue(target, nil, kind, "hello", :default)
      QueuedNotes.run(opts())
      expected = if kind in ["answer", "relaunch"], do: "waiting", else: "session_ended"
      assert QueuedNotes.get(note.id).state == expected
      assert QueuedNotes.get(note.id).claimed_at == nil
    end
  end

  test "restart preserves a waiting message and types it once" do
    {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)

    pid =
      start_supervised!(
        {Foreman.QueuedNoteMonitor, Keyword.put(opts(), :interval, :timer.hours(1))}
      )

    send(pid, :tick)
    :sys.get_state(pid)
    assert QueuedNotes.get(note.id).state == "entered"
    send(pid, :tick)
    :sys.get_state(pid)
    assert QueuedNotes.get(note.id).state == "entered"
  end

  test "restart fails a claimed attempt without typing it again" do
    {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)
    note |> Ecto.Changeset.change(state: "typing", claimed_at: @now) |> Foreman.Repo.update!()
    start_supervised!({Foreman.QueuedNoteMonitor, interval: :timer.hours(1), now: @now})
    assert QueuedNotes.get(note.id).state == "failed_while_typing"
    QueuedNotes.run(opts())
    assert QueuedNotes.get(note.id).state == "failed_while_typing"
  end

  test "two card questions coexist with an answer note and close with their card" do
    target = target()

    card =
      Foreman.Repo.insert!(%Foreman.Requests.Request{
        repo_key: "foreman",
        bead_id: "fm-jsa.3",
        kind: "decision",
        actor: "pi",
        state: "pending",
        facts: %{}
      })

    destination = %{session: target, request_id: card.id}
    {:ok, answer} = QueuedNotes.enqueue(destination, nil, "answer", "answer", :default)
    {:ok, first} = QueuedNotes.enqueue(destination, nil, "card_question", "first", :default)
    {:ok, second} = QueuedNotes.enqueue(destination, nil, "card_question", "second", :default)
    assert first.id != second.id
    assert QueuedNotes.for_request(card.id).id == answer.id
    card |> Ecto.Changeset.change(state: "answered") |> Foreman.Repo.update!()
    QueuedNotes.run(opts())
    assert QueuedNotes.get(first.id).state == "cancelled"
    assert QueuedNotes.get(second.id).state == "cancelled"
    assert QueuedNotes.get(answer.id).state == "entered"
  end

  test "competing runners do not claim two messages for the same pane" do
    target = target()

    other =
      agent_session(name: "other", pane_id: "%1")
      |> Ecto.Changeset.change(state: "idle", state_at: @now)
      |> Foreman.Repo.update!()

    {:ok, first} = QueuedNotes.enqueue(target, nil, "message", "first", :default)
    {:ok, second} = QueuedNotes.enqueue(other, nil, "message", "second", :default)
    parent = self()
    supervisor = start_supervised!(Task.Supervisor)

    type = fn _, text, _ ->
      send(parent, {:typing, self(), text})

      receive do
        :release -> :entered
      end
    end

    task =
      Task.Supervisor.async_nolink(supervisor, fn ->
        QueuedNotes.run(Keyword.put(opts(), :type, type))
      end)

    assert_receive {:typing, worker, "first"}
    QueuedNotes.run(opts())
    assert QueuedNotes.get(first.id).state == "typing"
    assert QueuedNotes.get(second.id).state == "waiting"
    send(worker, :release)
    Task.await(task)
    assert QueuedNotes.get(first.id).state == "entered"
    assert QueuedNotes.get(second.id).state == "waiting"
  end

  test "a resumed target is typed at its current pane, not the preflight pane" do
    target = target()
    {:ok, note} = QueuedNotes.enqueue(target, nil, "message", "hello", :default)

    ready = fn _, _ ->
      target |> Ecto.Changeset.change(pane_id: "%2") |> Foreman.Repo.update!()
      :ok
    end

    parent = self()

    type = fn source, _, _ ->
      send(parent, {:target, source.target})
      :entered
    end

    QueuedNotes.run(Keyword.merge(opts(), ready: ready, type: type))
    assert_received {:target, "%2"}
    assert QueuedNotes.get(note.id).state == "entered"
  end

  for state <-
        ~w(sent_started sent_not_started not_entered expired cancelled session_ended failed_while_typing) do
    test "restart retains #{state} without typing" do
      {:ok, note} = QueuedNotes.enqueue(target(), nil, "message", "hello", :default)
      note |> Ecto.Changeset.change(state: unquote(state)) |> Foreman.Repo.update!()
      never_type = fn _, _, _ -> flunk("terminal message was typed") end

      pid =
        start_supervised!(
          {Foreman.QueuedNoteMonitor,
           Keyword.merge(opts(), interval: :timer.hours(1), type: never_type)}
        )

      send(pid, :tick)
      :sys.get_state(pid)
      assert QueuedNotes.get(note.id).state == unquote(state)
    end
  end

  test "a message to a live build is stored with its sender and waits" do
    target = agent_session(name: "target")
    sender = agent_session(name: "sender")
    assert {:ok, note} = QueuedNotes.enqueue(target, sender, "message", "hello", :default)
    assert note.state == "waiting"
    assert note.coordinator_id == target.id
    assert note.sender_id == sender.id
    assert note.hold_until == nil
  end
end
