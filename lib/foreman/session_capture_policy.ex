defmodule Foreman.SessionCapturePolicy do
  @moduledoc "Last-screen save policy: changed polls at least 60 seconds apart; final saves take precedence."
  use Foreman.Fsm, observed_never_invalid: true

  initial(:empty)
  state(:empty)
  state(:poll)
  state(:final)

  event(:save, source: :observed)
  effects([:save])
  guard(:final?)
  guard(:due?)

  transition(:save, from: :empty, to: :final, guard: :final?, do: [save: :capture])
  transition(:save, from: :poll, to: :final, guard: :final?, do: [save: :capture])
  transition(:save, from: :final, to: :stay, guard: :final?, do: [save: :capture])

  transition(:save, from: :empty, to: :poll, do: [save: :capture])
  transition(:save, from: :poll, to: :stay, guard: :due?, do: [save: :capture])
  ignore(:save, from: [:poll, :final])

  def final?(_, %{reason: reason}), do: reason in ["exit", "stop", "park"]

  def due?(saved, %{output: output, at: at}),
    do:
      saved.output != output and DateTime.diff(at, saved.captured_at, :microsecond) >= 60_000_000

  def load(nil), do: :empty
  def load(%{reason: "poll"}), do: :poll
  def load(_), do: :final
end
