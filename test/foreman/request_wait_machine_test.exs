defmodule Foreman.RequestWaitMachineTest do
  use ExUnit.Case, async: true
  alias Foreman.RequestWait, as: WaitMachine

  test "missing ids have a sixty second grace period measured from wait start" do
    body = %{"error" => "not_found", "kind" => "refused"}

    assert WaitMachine.step(:waiting, {:response, body}, %{started_at: 0, now: 59_999}) ==
             {:not_found_yet, [warn: :not_found_yet, poll: :again]}

    assert WaitMachine.step(:not_found_yet, {:response, body}, %{started_at: 0, now: 60_000}) ==
             {:finished, [reply: :result]}

    assert WaitMachine.step(:not_found_yet, {:response, %{"state" => "pending"}}, %{
             started_at: 0,
             now: 10
           }) ==
             {:waiting, [poll: :again]}
  end

  test "missing-id recovery does not reset the outage warning limit" do
    assert WaitMachine.step(:not_found_yet, {:response, %{"kind" => "unavailable"}}, %{
             now: 1_000,
             started_at: 0,
             last_warning_at: 0
           }) ==
             {:retrying, [remember: :outage, poll: :again]}
  end

  test "waiting states poll, outcomes return, failure streaks warn once, timeout returns" do
    for state <- ~w(pending approved executing) do
      assert WaitMachine.step(:waiting, {:response, %{"state" => state}}, %{}) ==
               {:waiting, [poll: :again]}
    end

    for state <- ~w(answered declined withdrawn wrong_question superseded done failed) do
      assert WaitMachine.step(:waiting, {:response, %{"state" => state}}, %{}) ==
               {:finished, [reply: :result]}
    end

    assert WaitMachine.step(:waiting, {:response, %{"warning" => "unavailable"}}, %{}) ==
             {:retrying,
              [remember: :outage, warn: :unavailable, remember: :warning, poll: :again]}

    assert WaitMachine.step(:retrying, {:response, %{}}, %{now: 1, last_warning_at: 0}) ==
             {:retrying, [poll: :again]}

    assert WaitMachine.step(:retrying, {:response, %{"state" => "pending"}}, %{}) ==
             {:waiting, [poll: :again]}

    assert WaitMachine.step(:retrying, :timeout, %{}) == {:finished, [reply: :current]}

    assert WaitMachine.step(:waiting, :timeout, %{}) == {:finished, [reply: :current]}

    for event <- [:response, :timeout] do
      assert {:error, _} = WaitMachine.step(:finished, event, %{})
    end
  end
end
