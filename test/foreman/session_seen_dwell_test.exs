defmodule Foreman.SessionSeenDwellTest do
  use ExUnit.Case, async: true
  alias Foreman.SessionSeenDwell

  test "a completed look stops marking when any required fact disappears" do
    for missing <- [:shown, :visible, :focused] do
      view = Map.put(%{shown: true, visible: true, focused: true}, missing, false)
      assert {:off, []} = SessionSeenDwell.step(:watching, {:view, view}, %{})
    end
  end
end
