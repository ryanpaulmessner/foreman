defmodule Foreman.NextTarget do
  @moduledoc """
  Where the `n` key goes (spec decision 2). Pure: the caller loads the lists.

  The order is the pending cards in Needs you's order, then the Done sessions in the
  Sessions page order, then the first card again. `cards` is a list of card ids;
  `sessions` is every session in the Sessions page order as `{id, done?}`, so a session
  that was seen since it was shown still marks the place to go on from. `current` is what
  is open now: `{:card, id}`, `{:session, id}` or nil.
  """

  def next(cards, sessions, current) do
    done = for {id, true} <- sessions, do: {:session, id}
    order = Enum.map(cards, &{:card, &1}) ++ done

    case after_current(cards, sessions, current) do
      {:index, index} -> Enum.at(order, rem(index, max(length(order), 1)))
      {:after_session, position} -> after_session(sessions, position) || List.first(order)
      :start -> List.first(order)
    end
  end

  defp after_current(cards, _sessions, {:card, id}) do
    case Enum.find_index(cards, &(&1 == id)) do
      nil -> :start
      index -> {:index, index + 1}
    end
  end

  defp after_current(_cards, sessions, {:session, id}) do
    case Enum.find_index(sessions, &(elem(&1, 0) == id)) do
      nil -> :start
      position -> {:after_session, position}
    end
  end

  defp after_current(_, _, _), do: :start

  defp after_session(sessions, position) do
    sessions
    |> Enum.drop(position + 1)
    |> Enum.find_value(fn {id, done?} -> done? && {:session, id} end)
  end
end
