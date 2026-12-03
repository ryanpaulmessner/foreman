defmodule Foreman.DeliveryMachineTest do
  use ExUnit.Case, async: true

  for {state, event, next, effects} <- [
        {:confirming, :accepted, :finished, [reply: :saved]},
        {:confirming, :refused, :finished, [reply: :refused]},
        {:confirming, :conflict, :finished, [reply: :out_of_order]},
        {:confirming, :budget_ended, :spooling_after_timeout, [persist: :request]},
        {:sending, :rejected, :spooling_rejected, [persist: :request]},
        {:confirming, :rejected, :spooling_rejected, [persist: :request]},
        {:spooling_rejected, :saved, :finished, [reply: :queued]},
        {:spooling_rejected, :failed, :finished, [reply: :not_saved]},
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

  test "confirmed timeout resends instead of spooling" do
    assert Foreman.DeliveryMachine.step(:sending, :timed_out, %{confirmed: true}) ==
             {:confirming, [confirm: :request]}
  end

  for {state, events} <- [
        {:confirming, [:not_sent, :timed_out, :not_queued, :saved, :failed]},
        {:sending, [:budget_ended]},
        {:spooling_rejected, [:accepted, :refused, :rejected, :timed_out]},
        {:finished, [:rejected]},
        {:spooling_after_timeout, [:accepted, :refused, :conflict, :budget_ended]},
        {:finished, [:accepted, :refused, :conflict, :timed_out, :budget_ended, :saved, :failed]}
      ],
      event <- events do
    test "#{state} rejects #{event}" do
      assert Foreman.DeliveryMachine.step(unquote(state), unquote(event), %{confirmed: true}) ==
               {:error, {:invalid, unquote(state), unquote(event)}}
    end
  end

  test "accepted ends saved" do
    assert Foreman.DeliveryMachine.step(:sending, :accepted, %{}) ==
             {:finished, [reply: :saved]}
  end
end
