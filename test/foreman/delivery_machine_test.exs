defmodule Foreman.DeliveryMachineTest do
  use ExUnit.Case, async: true

  for {state, event, next, effects} <- [
        {:sending, :not_queued, :finished, [reply: :unavailable]},
        {:sending, :conflict, :finished, [reply: :out_of_order]},
        {:sending, :refused, :finished, [reply: :refused]},
        {:sending, :not_sent, :spooling_not_reached, [persist: :request]},
        {:sending, :timed_out, :spooling_after_timeout, [persist: :request]},
        {:spooling_not_reached, :saved, :finished, [reply: :queued]},
        {:spooling_not_reached, :failed, :finished, [reply: :not_saved]},
        {:spooling_after_timeout, :saved, :finished, [reply: :unknown]},
        {:spooling_after_timeout, :failed, :finished, [reply: :unknown]}
      ] do
    test "#{state} / #{event} ends #{next} with #{inspect(effects)}" do
      assert Foreman.DeliveryMachine.step(unquote(state), unquote(event), %{}) ==
               {unquote(next), unquote(effects)}
    end
  end

  test "accepted ends saved" do
    assert Foreman.DeliveryMachine.step(:sending, :accepted, %{}) ==
             {:finished, [reply: :saved]}
  end
end
