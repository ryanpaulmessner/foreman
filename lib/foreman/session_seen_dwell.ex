defmodule Foreman.SessionSeenDwell do
  @moduledoc "A continuous two-second look at the visible, focused Recent output tab."
  use Foreman.Fsm, observed_never_invalid: true
  initial(:off)
  state(:off)
  state(:timing, exit: [cancel: :dwell])
  state(:watching)
  event(:view, source: :observed)
  event(:elapsed, source: :observed)
  effects([:timer, :cancel, :seen])
  guard(:looking?)
  guard(:away?)

  transition(:view, from: :off, to: :timing, guard: :looking?, do: [timer: :dwell])
  transition(:view, from: :timing, to: :off, guard: :away?)
  transition(:view, from: :watching, to: :stay, guard: :looking?, do: [seen: :session])
  transition(:view, from: :watching, to: :off)
  ignore(:view, from: [:off, :timing])
  transition(:elapsed, from: :timing, to: :watching, do: [seen: :session])
  ignore(:elapsed, from: [:off, :watching])

  def looking?(_, view), do: view.shown and view.visible and view.focused
  def away?(data, view), do: not looking?(data, view)
end
