defmodule Foreman.SessionStatusConfirmation do
  @moduledoc "Two consecutive matching observations; errors preserve the previous read."
  use Foreman.Fsm
  initial(:empty)
  state(:empty)
  state(:once)
  state(:confirmed)
  event(:match)
  event(:reset)
  transition(:match, from: :empty, to: :once)
  transition(:match, from: [:once, :confirmed], to: :confirmed)
  transition(:reset, from: :any, to: :empty)
end
