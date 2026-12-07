defmodule Foreman.RestartBatch do
  @moduledoc """
  A restart batch (spec decision 6 and the design pack's state diagram). `none` is the
  board with no open batch. Open states: offered, resuming, done. Closed: dismissed,
  expired, interrupted.

  Nothing in this machine starts a session before Ryan presses Resume: only `resume`
  leads to `start` effects, and only with one or more checked rows. `Foreman.RestartBatches`
  runs `restart`, `check`, `resume`, `dismiss`, `expire` and `row_finished`;
  `Foreman.RestartResume` (the runner) runs `board_started` when it starts.

  Guard data: `restarted_at` and `now` for `expire`; `rows_left` for `row_finished`;
  `checked` (the number of checked rows) for `resume`.
  """
  use Foreman.Fsm, observed_never_invalid: true

  @day 86_400

  initial(:none)
  state(:none)
  state(:offered)
  state(:resuming)
  state(:done)
  state(:dismissed)
  state(:expired)
  state(:interrupted)

  group(:open, [:offered, :resuming, :done])
  group(:closed, [:dismissed, :expired, :interrupted])

  event(:restart, source: :observed)
  event(:check)
  event(:resume)
  event(:dismiss)
  event(:expire, source: :observed)
  event(:row_finished, source: :observed)
  event(:board_started, source: :observed)

  effects([:create, :add, :offer, :write, :start])
  guard(:day_passed?)
  guard(:rows_left?)
  guard(:any_checked?)

  transition(:restart, from: :none, to: :offered, do: [create: :batch, add: :rows])
  transition(:restart, from: :offered, to: :stay, do: [add: :rows])
  transition(:restart, from: [:resuming, :done], to: :interrupted, do: [offer: :batch])

  transition(:check, from: :offered, to: :stay, do: [write: :check])

  transition(:resume,
    from: :offered,
    to: :resuming,
    guard: :any_checked?,
    do: [start: :rows]
  )

  transition(:dismiss, from: [:offered, :done], to: :dismissed)
  transition(:expire, from: :offered, to: :expired, guard: :day_passed?)
  transition(:expire, from: :done, to: :dismissed, guard: :day_passed?)

  transition(:row_finished,
    from: :resuming,
    to: :stay,
    guard: :rows_left?,
    do: [start: :next]
  )

  transition(:row_finished, from: :resuming, to: :done)
  transition(:board_started, from: :resuming, to: :stay, do: [start: :next])

  invalid([:check, :resume, :dismiss], from: :any)

  ignore([:restart, :expire, :row_finished, :board_started], from: :any)

  @doc "24 h passed since the restart that the batch shows."
  def day_passed?(%{restarted_at: at, now: now}, _), do: DateTime.diff(now, at, :second) >= @day
  def day_passed?(_, _), do: false

  def rows_left?(data, _), do: Map.get(data, :rows_left) == true

  @doc "Resume starts something only when one or more rows are checked."
  def any_checked?(data, _), do: is_integer(Map.get(data, :checked)) and data.checked > 0

  def load(nil), do: :none
  def load(%{state: state}), do: String.to_existing_atom(state)
  def dump(state), do: Atom.to_string(state)
end
