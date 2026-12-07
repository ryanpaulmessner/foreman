defmodule Foreman.QueuedNoteTest do
  use ExUnit.Case, async: true
  alias Foreman.QueuedNote
  @now ~U[2026-12-03 12:00:00Z]

  test "an idle empty live target is claimed before typing" do
    assert QueuedNote.step(:waiting, {:tick, %{live: true, ready: true}}, %{}) ==
             {:typing, [save: :claim, type: :note]}
  end

  test "a busy target or a nonempty box cannot be claimed" do
    assert QueuedNote.step(:waiting, {:tick, %{live: true, ready: false}}, %{}) == {:waiting, []}
  end

  test "hold expiry wins over readiness" do
    assert QueuedNote.step(
             :waiting,
             {:tick, %{now: @now, hold_until: @now, live: true, ready: true}},
             %{}
           ) == {:expired, [save: :expired]}
  end

  test "a waiting message can be cancelled" do
    assert QueuedNote.step(:waiting, :withdraw, %{}) == {:cancelled, [save: :withdrawn]}
  end

  test "ended targets terminate ordinary messages" do
    for kind <- ~w(card_question message note_to_all cli_send) do
      assert QueuedNote.step(:waiting, {:tick, %{live: false, kind: kind}}, %{}) ==
               {:session_ended, [save: :session_ended]}
    end
  end

  test "answer and relaunch notes wait for their coordinator to resume" do
    for kind <- ~w(answer relaunch) do
      assert QueuedNote.step(:waiting, {:tick, %{live: false, kind: kind}}, %{}) == {:waiting, []}
    end
  end

  test "only refusal before any key returns an attempt to waiting" do
    assert QueuedNote.step(:typing, :refused, %{}) == {:waiting, [save: :release]}
  end

  test "Enter starts the after-Enter watch" do
    assert QueuedNote.step(:typing, :entered, %{}) == {:entered, [save: :entered]}
  end

  test "a mismatched or unreadable box ends not entered" do
    assert QueuedNote.step(:typing, :not_entered, %{}) == {:not_entered, [save: :not_entered]}
  end

  test "a typing error is terminal" do
    assert QueuedNote.step(:typing, :failed_while_typing, %{}) ==
             {:failed_while_typing, [save: :typing_failed]}
  end

  test "no result for sixty seconds is terminal" do
    assert QueuedNote.step(
             :typing,
             {:tick, %{now: @now, claimed_at: DateTime.add(@now, -60)}},
             %{}
           ) == {:failed_while_typing, [save: :lost]}

    assert QueuedNote.step(
             :typing,
             {:tick, %{now: @now, claimed_at: DateTime.add(@now, -59)}},
             %{}
           ) == {:typing, []}
  end

  test "an answered or closed card cancels its waiting question" do
    assert QueuedNote.step(:waiting, {:tick, %{card_closed: true}}, %{}) ==
             {:cancelled, [save: :card_closed]}
  end

  test "working within ten seconds means sent and started" do
    assert QueuedNote.step(
             :entered,
             {:started, %{now: @now, entered_at: DateTime.add(@now, -10)}},
             %{}
           ) == {:sent_started, [save: :sent_started]}

    assert QueuedNote.step(
             :entered,
             {:started, %{now: @now, entered_at: DateTime.add(@now, -11)}},
             %{}
           ) == {:entered, []}
  end

  test "ten seconds without working means sent but not started" do
    assert QueuedNote.step(
             :entered,
             {:tick, %{now: @now, entered_at: DateTime.add(@now, -10)}},
             %{}
           ) == {:sent_not_started, [save: :sent_not_started]}
  end

  test "restart retains waiting and never replays typing or entered" do
    assert QueuedNote.step(:waiting, :restart, %{}) == {:waiting, []}
    assert QueuedNote.step(:typing, :restart, %{}) == {:failed_while_typing, [save: :lost]}

    assert QueuedNote.step(:entered, :restart, %{}) ==
             {:sent_not_started, [save: :sent_not_started]}
  end

  test "every terminal state rejects retyping and cancellation" do
    for state <- [
          :sent_started,
          :sent_not_started,
          :not_entered,
          :expired,
          :cancelled,
          :session_ended,
          :failed_while_typing
        ] do
      assert QueuedNote.step(state, {:tick, %{live: true, ready: true}}, %{}) == {state, []}
      assert QueuedNote.step(state, :restart, %{}) == {state, []}

      for event <- [:entered, :refused, :not_entered, :failed_while_typing, :withdraw],
          do: assert({:error, _} = QueuedNote.step(state, event, %{}))
    end
  end

  test "stored states load without creating atoms" do
    assert QueuedNote.load("typing") == :typing
    assert_raise ArgumentError, fn -> QueuedNote.load("unknown") end
  end
end
