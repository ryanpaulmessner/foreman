defmodule Foreman.SessionClientsTest do
  use ExUnit.Case, async: true
  alias Foreman.SessionClients

  test "focus events distinguish explicit blur from unavailable focus" do
    runner = fn "tmux", ["-N", "-L", "scratch", "list-clients", "-F", format], _ ->
      assert format =~ "\#{pane_id}"
      assert format =~ "\#{focus-events}"

      {"one\t%1\tattached,focused,UTF-8\t1\t100\ntwo\t%2\tattached,UTF-8\t1\t99\nthree\t%3\tattached,focused,UTF-8\t0\t98\n",
       0}
    end

    assert {:ok, clients} = SessionClients.list("scratch", runner: runner)

    assert Enum.sort_by(clients, & &1.id) == [
             %{id: "one", pane: "%1", focused: true, activity: 100},
             %{id: "three", pane: "%3", focused: nil, activity: 98},
             %{id: "two", pane: "%2", focused: false, activity: 99}
           ]
  end

  test "an absent server has no clients, rather than blocking the other server" do
    assert SessionClients.list("scratch",
             runner: fn _, _, _ -> {"no server running on /tmp/tmux/scratch\n", 1} end
           ) == {:ok, []}
  end

  test "malformed output and command failures fail closed" do
    for response <- [{"bad\n", 0}, {"unavailable", 1}] do
      assert SessionClients.list("scratch", runner: fn _, _, _ -> response end) ==
               {:error, :tmux_unavailable}
    end
  end
end
