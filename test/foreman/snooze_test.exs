defmodule Foreman.SnoozeTest do
  use ExUnit.Case, async: true
  alias Foreman.Snooze

  test "the clock wakes a snooze only when its time arrives" do
    data = %{until: ~U[2026-12-03 19:00:00Z]}

    assert Snooze.step(:snoozed, {:tick, %{now: ~U[2026-12-03 18:59:59Z]}}, data) ==
             {:snoozed, []}

    assert Snooze.step(:snoozed, {:tick, %{now: ~U[2026-12-03 19:00:00Z]}}, data) ==
             {:woke, [wake: :time]}
  end

  test "Wake or Undo wakes by hand" do
    assert Snooze.step(:snoozed, :wake, %{}) == {:woke, [wake: :by_hand]}
  end

  test "a changed card or waiting session wakes early" do
    assert Snooze.step(:snoozed, :changed, %{}) == {:woke, [wake: :early]}
  end

  test "closing the subject ends its snooze without a wake" do
    assert Snooze.step(:snoozed, :closed, %{}) == {:ended, [save: :ended]}
  end

  test "picking another time keeps the snooze and replaces its time" do
    assert Snooze.step(:snoozed, :pick, %{}) == {:snoozed, [save: :until]}
  end

  test "picking a time starts a snooze" do
    assert Snooze.step(:new, :pick, %{}) == {:snoozed, [save: :until]}
  end
end
