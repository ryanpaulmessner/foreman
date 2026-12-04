defmodule Foreman.NextTargetTest do
  use ExUnit.Case, async: true
  alias Foreman.NextTarget

  # Follows `n` from nothing open, `times` presses, marking each Done session seen once it
  # has been shown (as a 2 s peek would).
  defp walk(cards, sessions, times) do
    {path, _, _} =
      Enum.reduce(1..times, {[], nil, sessions}, fn _, {path, current, sessions} ->
        target = NextTarget.next(cards, sessions, current)

        sessions =
          case target do
            {:session, id} -> Enum.map(sessions, fn {s, done?} -> {s, done? and s != id} end)
            _ -> sessions
          end

        {path ++ [target], target, sessions}
      end)

    path
  end

  test "nothing pending and nothing Done goes nowhere" do
    assert NextTarget.next([], [], nil) == nil
    assert NextTarget.next([], [{"s1", false}], nil) == nil
    assert NextTarget.next([], [{"s1", false}], {:session, "s1"}) == nil
  end

  test "no cards and one Done session goes to that session" do
    assert NextTarget.next([], [{"s0", false}, {"s1", true}], nil) == {:session, "s1"}
  end

  test "one card and one Done session goes card, session, card" do
    assert walk(["c1"], [{"s0", false}, {"s1", true}], 3) ==
             [{:card, "c1"}, {:session, "s1"}, {:card, "c1"}]
  end

  test "several cards then the Done sessions in page order, then the first card again" do
    sessions = [{"s1", false}, {"s2", true}, {"s3", false}, {"s4", true}, {"s5", true}]

    assert walk(["c1", "c2"], sessions, 6) == [
             {:card, "c1"},
             {:card, "c2"},
             {:session, "s2"},
             {:session, "s4"},
             {:session, "s5"},
             {:card, "c1"}
           ]
  end

  test "a session that is still Done when n is pressed goes on to the next one" do
    sessions = [{"s2", true}, {"s4", true}]
    assert NextTarget.next(["c1"], sessions, {:session, "s2"}) == {:session, "s4"}
    assert NextTarget.next(["c1"], sessions, {:session, "s4"}) == {:card, "c1"}
  end

  test "the open card starts the order; an unknown card or session starts from the top" do
    sessions = [{"s1", true}]
    assert NextTarget.next(["c1", "c2"], sessions, {:card, "c1"}) == {:card, "c2"}
    assert NextTarget.next(["c1", "c2"], sessions, {:card, "c2"}) == {:session, "s1"}
    assert NextTarget.next(["c1", "c2"], sessions, {:card, "gone"}) == {:card, "c1"}
    assert NextTarget.next(["c1", "c2"], sessions, {:session, "gone"}) == {:card, "c1"}
  end

  test "a peek of a session that is not Done goes to the next Done one after it" do
    sessions = [{"s1", true}, {"s2", false}, {"s3", true}]
    assert NextTarget.next(["c1"], sessions, {:session, "s2"}) == {:session, "s3"}
  end

  test "with no cards the Done sessions wrap" do
    sessions = [{"s1", true}, {"s2", true}]
    assert NextTarget.next([], sessions, {:session, "s2"}) == {:session, "s1"}
    assert NextTarget.next([], [{"s1", true}], {:session, "s1"}) == {:session, "s1"}
  end

  test "with cards only it wraps through the cards" do
    assert walk(["c1", "c2"], [], 3) == [{:card, "c1"}, {:card, "c2"}, {:card, "c1"}]
  end
end
