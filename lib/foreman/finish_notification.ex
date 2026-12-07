defmodule Foreman.FinishNotification do
  @moduledoc """
  One finish notification per session finish (sessions-polish decision 8). A finish
  waits until 5 s after it became Done (its finish, or the wake of its session snooze),
  then `:due` decides it once: still Done, eligible, turned on and recent sends it;
  a snoozed session keeps waiting for its wake; anything else skips it for good.
  Only `notified` and `skipped` are stored; `waiting` is a finish with no stored row.
  """
  use Foreman.Fsm, observed_never_invalid: true

  initial(:waiting)
  state(:waiting)
  state(:notified)
  state(:skipped)
  event(:due, source: :observed)
  effects([:post, :save])
  guard(:snoozed?)
  guard(:postable?)

  transition(:due, from: :waiting, to: :stay, guard: :snoozed?)

  transition(:due,
    from: :waiting,
    to: :notified,
    guard: :postable?,
    do: [save: :notified, post: :notification]
  )

  transition(:due, from: :waiting, to: :skipped, do: [save: :skipped])
  ignore(:due, from: :any)

  def snoozed?(data, _), do: Map.get(data, :snoozed, false)

  def postable?(%{done: true, eligible: true, enabled: true, recent: true}, _), do: true
  def postable?(_, _), do: false
end
