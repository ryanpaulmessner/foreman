defmodule Foreman.RestartBatchRow do
  @moduledoc """
  One session's result in a restart batch (spec decision 5). `offer` makes the row:
  `waiting` when the session can resume, else `not_resumed` (no checkbox, with the
  board's reason). `check` changes the check of a waiting row. After Resume, the runner
  (`Foreman.RestartResume`) starts a checked waiting row (`start`) or skips it when its
  session already runs (`already_running`); a starting row ends as `resumed` (`live`),
  `not_resumed` (`failed`) or `unconfirmed` (`timeout`: 60 s passed; `pin_unconfirmed`:
  Pi did not show the stored model as pinned). Nothing moves a row back to `waiting`, so
  a row starts at most one time.
  """
  use Foreman.Fsm, observed_never_invalid: true

  initial(:none)
  state(:none)
  state(:waiting)
  state(:starting)
  state(:resumed)
  state(:not_resumed)
  state(:unconfirmed)
  state(:skipped)

  event(:offer, source: :observed)
  event(:check)
  event(:start)
  event(:already_running, source: :observed)
  event(:live, source: :observed)
  event(:failed, source: :observed)
  event(:timeout, source: :observed)
  event(:pin_unconfirmed, source: :observed)

  effects([:write])
  guard(:resumable?)

  transition(:offer, from: :none, to: :waiting, guard: :resumable?, do: [write: :row])
  transition(:offer, from: :none, to: :not_resumed, do: [write: :row])
  transition(:check, from: :waiting, to: :stay, do: [write: :check])
  transition(:start, from: :waiting, to: :starting)
  transition(:already_running, from: :waiting, to: :skipped)
  transition(:live, from: :starting, to: :resumed)
  transition(:failed, from: :starting, to: :not_resumed)
  transition([:timeout, :pin_unconfirmed], from: :starting, to: :unconfirmed)

  invalid([:check, :start], from: :any)
  ignore([:offer, :already_running, :live, :failed, :timeout, :pin_unconfirmed], from: :any)

  def resumable?(data, _), do: Map.get(data, :resumable) == true

  def load(%{result: result}), do: String.to_existing_atom(result)
  def dump(state), do: Atom.to_string(state)
end
