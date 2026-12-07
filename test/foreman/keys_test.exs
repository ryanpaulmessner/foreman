defmodule Foreman.KeysTest do
  use ExUnit.Case, async: true

  test "the board binds exactly the approved keys, with the picker keys and one chord" do
    assert Enum.map(Foreman.Keys.bindings(), &{&1.prefix, &1.mod, &1.key, &1.action}) == [
             {nil, nil, "j", "down"},
             {nil, nil, "k", "up"},
             {nil, nil, "Enter", "open"},
             {nil, nil, " ", "peek"},
             {nil, nil, "n", "next"},
             {nil, nil, "g", "prefix"},
             {"g", nil, "n", "/needs-you"},
             {"g", nil, "s", "/sessions"},
             {"g", nil, "a", "/answers"},
             {"g", nil, "i", "/"},
             {"g", nil, "w", "/week"},
             {"g", nil, "p", "/pull-requests"},
             {nil, nil, "/", "picker"},
             {nil, "Meta", "k", "picker"},
             {nil, "Control", "k", "picker"},
             {nil, nil, "?", "keys"},
             {nil, nil, "Escape", "escape"}
           ]
  end

  test "the picker keys read as keys in the list" do
    labels =
      for %{action: "picker"} = binding <- Foreman.Keys.bindings(),
          do: {binding.label, binding.description}

    assert labels == [
             {"/", "Open the go-to picker"},
             {"Cmd+K", "Open the go-to picker"},
             {"Ctrl+K", "Open the go-to picker"}
           ]
  end

  test "the Keys list's picker filters are the picker's chips, d included" do
    assert Enum.map(Foreman.Keys.picker_filters(), &{&1.label, &1.description}) == [
             {"w then Space", "Only Waiting sessions"},
             {"d then Space", "Only Done sessions"},
             {"k then Space", "Only Working sessions"},
             {"i then Space", "Only Idle sessions"}
           ]
  end

  test "a prefix is consumed by the next key or reset on typing" do
    assert Foreman.Keys.step(:ready, :prefix, %{}) == {:go, []}
    assert Foreman.Keys.step(:go, :key, %{}) == {:ready, []}
    assert Foreman.Keys.step(:go, :reset, %{}) == {:ready, []}
  end
end
