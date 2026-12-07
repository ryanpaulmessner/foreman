defmodule Foreman.SessionDisclosure do
  @moduledoc "Session folds. New waiting builds override a browser restore until the next manual toggle."
  use Foreman.Fsm
  initial(:expanded)
  state(:expanded)
  state(:collapsed)
  state(:attention)
  event(:toggle)
  event(:restore)
  event(:waiting)
  transition(:toggle, from: :collapsed, to: :expanded)
  transition(:toggle, from: [:expanded, :attention], to: :collapsed)
  transition(:restore, from: :attention, to: :stay)
  transition(:restore, from: [:expanded, :collapsed], to: :collapsed)
  transition(:waiting, from: :any, to: :attention)
end
