defmodule Foreman.SessionMessageBox do
  @moduledoc """
  Send message on the session page (safe-send spec, UI states). The line under the box
  follows the session's newest stored message (`Foreman.QueuedNote` owns delivery):

  - `waiting`: the message waits or is being typed; the box is off and Cancel shows.
  - `sent`: Enter went in less than 10 s ago ("Sent <time> ago."); `timer` asks the page
    to look again when the 10 s end.
  - `result`: sent but not started, not entered, failed while typing, or session ended;
    the same lines as on a card.
  - `empty`: no message, an older sent one, or a cancelled or expired one.

  Send is accepted when no message waits. Cancel is accepted only while one waits; its
  `restore` effect puts the text back in the box.
  """
  use Foreman.Fsm

  @sent_ms 10_000
  def sent_ms, do: @sent_ms

  initial(:empty)
  state(:empty)
  state(:waiting)
  state(:sent)
  state(:result)
  event(:observed, source: :observed)
  event(:send)
  event(:cancel)
  effects([:queue, :restore, :timer])
  guard(:waiting?)
  guard(:sent?)
  guard(:result?)

  transition(:observed, from: :any, to: :waiting, guard: :waiting?)
  transition(:observed, from: :any, to: :sent, guard: :sent?, do: [timer: :sent])
  transition(:observed, from: :any, to: :result, guard: :result?)
  transition(:observed, from: :any, to: :empty)
  transition(:send, from: [:empty, :sent, :result], to: :stay, do: [queue: :message])
  transition(:cancel, from: :waiting, to: :empty, do: [restore: :text])
  invalid([:send, :cancel], from: :any)

  @doc "The `observed` payload for a stored message (or nil) at `now`."
  def observation(nil, now), do: %{state: nil, entered_at: nil, now: now}
  def observation(note, now), do: %{state: note.state, entered_at: note.entered_at, now: now}

  def waiting?(_, %{state: state}), do: state in ["waiting", "typing"]

  def sent?(_, %{state: state, entered_at: %DateTime{} = at, now: now})
      when state in ["entered", "sent_started"],
      do: DateTime.diff(now, at, :millisecond) < @sent_ms

  def sent?(_, _), do: false

  def result?(_, %{state: state}),
    do: state in ["sent_not_started", "not_entered", "failed_while_typing", "session_ended"]
end
