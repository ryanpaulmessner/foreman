defmodule Foreman.SessionSeen do
  @moduledoc "Pure seen decision from terminal observations and a qualified board signal."
  alias Foreman.SessionStatusConfirmation

  @doc "Previous is client-id => confirmation state; board is true only after its dwell."
  def seen?(pane, clients, previous, board, now) do
    board or
      Enum.any?(observe(pane, clients, previous, now), fn {_, state} -> state == :confirmed end)
  end

  def observe(pane, clients, previous, now) do
    Map.new(clients, fn client ->
      looking = is_binary(pane) and client.pane == pane and focused?(client, now)

      {state, []} =
        SessionStatusConfirmation.step(
          Map.get(previous, client.id, :empty),
          if(looking, do: :match, else: :reset),
          %{}
        )

      {client.id, state}
    end)
  end

  def reset(previous) do
    Map.new(previous, fn {client, state} ->
      {state, []} = SessionStatusConfirmation.step(state, :reset, %{})
      {client, state}
    end)
  end

  defp focused?(%{focused: nil, activity: activity}, now) when is_integer(activity),
    do: (now - activity) in 0..10

  defp focused?(client, _now), do: client.focused == true
end
