defmodule Foreman.Snooze do
  @moduledoc "Snooze lifecycle for cards and sessions. Time is supplied by the caller."
  use Foreman.Fsm

  initial(:new)
  state(:new)
  state(:snoozed)
  state(:woke)
  state(:ended)
  event(:pick)
  event(:wake)
  event(:tick, source: :observed)
  event(:changed, source: :observed)
  event(:closed, source: :observed)
  effects([:save, :wake])
  guard(:due?)
  transition(:pick, from: [:new, :snoozed], to: :snoozed, do: [save: :until])
  transition(:wake, from: :snoozed, to: :woke, do: [wake: :by_hand])
  invalid([:pick, :wake], from: :any)
  transition(:tick, from: :snoozed, to: :woke, guard: :due?, do: [wake: :time])
  transition(:changed, from: :snoozed, to: :woke, do: [wake: :early])
  transition(:closed, from: :snoozed, to: :ended, do: [save: :ended])
  ignore([:tick, :changed, :closed], from: :any)

  def due?(%{until: until}, %{now: now}), do: DateTime.compare(now, until) != :lt
  def due?(_, _), do: false
end
