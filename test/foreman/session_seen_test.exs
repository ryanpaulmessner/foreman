defmodule Foreman.SessionSeenTest do
  use ExUnit.Case, async: true
  alias Foreman.SessionSeen

  test "the active pane of a focused client is seen on two ticks" do
    clients = [%{id: "tty1", pane: "%1", focused: true, activity: 0}]
    assert SessionSeen.seen?("%1", clients, %{"tty1" => :once}, false, 100)
  end

  test "one tick is not seen" do
    refute SessionSeen.seen?("%1", [client(true)], %{}, false, 100)
  end

  test "no focus fact uses activity within ten seconds" do
    assert SessionSeen.seen?("%1", [client(nil, 90)], %{"tty1" => :once}, false, 100)
  end

  test "older activity is not seen" do
    refute SessionSeen.seen?("%1", [client(nil, 89)], %{"tty1" => :once}, false, 100)
  end

  test "a qualified board signal is seen without a terminal" do
    assert SessionSeen.seen?(nil, [], %{}, true, 100)
  end

  test "explicit blur does not fall back to recent activity" do
    refute SessionSeen.seen?("%1", [client(false, 100)], %{"tty1" => :once}, false, 100)
  end

  test "a different pane or client cannot confirm the previous read" do
    refute SessionSeen.seen?("%2", [client(true)], %{"tty1" => :once}, false, 100)
    refute SessionSeen.seen?("%1", [client(true)], %{"tty2" => :once}, false, 100)
  end

  test "an absent client drops its confirmation" do
    assert SessionSeen.observe("%1", [], %{"tty1" => :once}, 100) == %{}
  end

  defp client(focused, activity \\ 0),
    do: %{id: "tty1", pane: "%1", focused: focused, activity: activity}
end
