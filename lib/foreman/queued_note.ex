defmodule Foreman.QueuedNote do
  @moduledoc "A durable pane message. Only refusal before any key permits another attempt."
  use Foreman.Fsm

  def stale_after, do: 60

  initial(:waiting)
  state(:waiting)
  state(:typing)
  state(:entered)
  state(:sent_started)
  state(:sent_not_started)
  state(:not_entered)
  state(:expired)
  state(:cancelled)
  state(:session_ended)
  state(:failed_while_typing)

  group(:done, [
    :sent_started,
    :sent_not_started,
    :not_entered,
    :expired,
    :cancelled,
    :session_ended,
    :failed_while_typing
  ])

  event(:tick, source: :observed)
  event(:entered, source: :observed)
  event(:refused, source: :observed)
  event(:not_entered, source: :observed)
  event(:failed_while_typing, source: :observed)
  event(:started, source: :observed)
  event(:restart, source: :observed)
  event(:prompt_text, source: :observed)
  event(:withdraw)
  effects([:save, :type])
  guard(:expired?)
  guard(:card_closed?)
  guard(:ended?)
  guard(:ready?)
  guard(:stale?)
  guard(:start_timeout?)
  guard(:started_in_time?)

  transition(:tick,
    from: :waiting,
    to: :cancelled,
    guard: :card_closed?,
    do: [save: :card_closed]
  )

  transition(:tick, from: :waiting, to: :expired, guard: :expired?, do: [save: :expired])

  transition(:tick,
    from: :waiting,
    to: :session_ended,
    guard: :ended?,
    do: [save: :session_ended]
  )

  transition(:tick, from: :waiting, to: :typing, guard: :ready?, do: [save: :claim, type: :note])
  transition(:tick, from: :typing, to: :failed_while_typing, guard: :stale?, do: [save: :lost])

  transition(:tick,
    from: :entered,
    to: :sent_not_started,
    guard: :start_timeout?,
    do: [save: :sent_not_started]
  )

  ignore(:tick, from: :any)
  transition(:entered, from: :typing, to: :entered, do: [save: :entered])
  transition(:refused, from: :typing, to: :waiting, do: [save: :release])
  transition(:not_entered, from: :typing, to: :not_entered, do: [save: :not_entered])

  transition(:failed_while_typing,
    from: :typing,
    to: :failed_while_typing,
    do: [save: :typing_failed]
  )

  transition(:started,
    from: :entered,
    to: :sent_started,
    guard: :started_in_time?,
    do: [save: :sent_started]
  )

  ignore(:started, from: :any)
  transition(:restart, from: :typing, to: :failed_while_typing, do: [save: :lost])
  transition(:restart, from: :entered, to: :sent_not_started, do: [save: :sent_not_started])
  ignore(:restart, from: :any)
  transition(:withdraw, from: :waiting, to: :cancelled, do: [save: :withdrawn])
  # A check found the target idle with text in its prompt: the message stays waiting and
  # the row records when, so the waiting line can name the draft (fm-jsa.10).
  transition(:prompt_text, from: :waiting, to: :waiting, do: [save: :prompt_text])
  ignore(:prompt_text, from: :any)
  invalid([:entered, :refused, :not_entered, :failed_while_typing, :withdraw], from: :any)

  def expired?(_, %{now: now, hold_until: %DateTime{} = at}), do: DateTime.compare(now, at) != :lt
  def expired?(_, _), do: false
  def card_closed?(_, data), do: Map.get(data, :card_closed, false)
  def ended?(_, data), do: data[:live] == false and data[:kind] not in ["answer", "relaunch"]
  def ready?(_, data), do: data[:live] == true and data[:ready] == true

  def stale?(_, %{now: now, claimed_at: %DateTime{} = at}),
    do: DateTime.diff(now, at, :millisecond) >= 60_000

  def stale?(_, _), do: false

  def start_timeout?(_, %{now: now, entered_at: %DateTime{} = at}),
    do: DateTime.diff(now, at, :millisecond) >= 10_000

  def start_timeout?(_, _), do: false

  def started_in_time?(_, %{now: now, entered_at: %DateTime{} = at}),
    do: DateTime.diff(now, at, :millisecond) in 0..10_000

  def started_in_time?(_, _), do: false

  def load(text) do
    Enum.find(__fsm__(:states), &(to_string(&1) == text)) ||
      raise ArgumentError, "unknown queued note state #{inspect(text)}"
  end
end
