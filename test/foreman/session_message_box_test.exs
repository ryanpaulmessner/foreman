defmodule Foreman.SessionMessageBoxTest do
  @moduledoc "The session page's Send message box: one test per row of its table."
  use ExUnit.Case, async: true
  alias Foreman.SessionMessageBox, as: M

  @now ~U[2026-12-04 12:00:10.000000Z]
  @states [:empty, :waiting, :sent, :result]

  defp observe(from, state, entered_at \\ nil),
    do: M.step(from, {:observed, %{state: state, entered_at: entered_at, now: @now}}, %{})

  test "a waiting or typing message turns the box off" do
    for from <- @states,
        state <- ["waiting", "typing"],
        do: assert(observe(from, state) == {:waiting, []})
  end

  test "Enter less than 10 s ago is sent, with a timer; at 10 s it is empty" do
    for from <- @states, state <- ["entered", "sent_started"] do
      assert observe(from, state, DateTime.add(@now, -9_999, :millisecond)) ==
               {:sent, [timer: :sent]}

      assert observe(from, state, DateTime.add(@now, -10_000, :millisecond)) == {:empty, []}
    end
  end

  test "the end states the card shows are a result line" do
    for from <- @states,
        state <- ["sent_not_started", "not_entered", "failed_while_typing", "session_ended"],
        do: assert(observe(from, state, @now) == {:result, []})
  end

  test "no message, cancelled and expired are empty" do
    for from <- @states,
        state <- [nil, "cancelled", "expired"],
        do: assert(observe(from, state) == {:empty, []})
  end

  test "Send is accepted unless a message waits" do
    for from <- [:empty, :sent, :result],
        do: assert(M.step(from, :send, %{}) == {from, [queue: :message]})

    assert M.step(:waiting, :send, %{}) == {:error, {:invalid, :waiting, :send}}
  end

  test "Cancel only while a message waits, and it restores the text" do
    assert M.step(:waiting, :cancel, %{}) == {:empty, [restore: :text]}

    for from <- [:empty, :sent, :result],
        do: assert(M.step(from, :cancel, %{}) == {:error, {:invalid, from, :cancel}})
  end
end
