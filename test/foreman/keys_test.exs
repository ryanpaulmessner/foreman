defmodule Foreman.KeysTest do
  use ExUnit.Case, async: true

  test "the board binds exactly the approved keys, leaving picker keys unbound" do
    assert Enum.map(Foreman.Keys.bindings(), &{&1.prefix, &1.key, &1.action}) == [
             {nil, "j", "down"},
             {nil, "k", "up"},
             {nil, "Enter", "open"},
             {nil, " ", "peek"},
             {nil, "n", "next"},
             {nil, "g", "prefix"},
             {"g", "n", "/needs-you"},
             {"g", "s", "/sessions"},
             {"g", "a", "/answers"},
             {"g", "i", "/"},
             {"g", "w", "/week"},
             {"g", "p", "/pull-requests"},
             {nil, "?", "keys"},
             {nil, "Escape", "escape"}
           ]
  end

  test "a prefix is consumed by the next key or reset on typing" do
    assert Foreman.Keys.step(:ready, :prefix, %{}) == {:go, []}
    assert Foreman.Keys.step(:go, :key, %{}) == {:ready, []}
    assert Foreman.Keys.step(:go, :reset, %{}) == {:ready, []}
  end
end
