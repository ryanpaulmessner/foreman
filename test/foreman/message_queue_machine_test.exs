defmodule Foreman.MessageQueueMachineTest do
  use ExUnit.Case, async: true
  alias Foreman.QueuedNote

  test "new messages wait under the shared message machine" do
    assert QueuedNote.__fsm__(:initial) == :waiting
  end
end
