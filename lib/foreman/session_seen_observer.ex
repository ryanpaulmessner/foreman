defmodule Foreman.SessionSeenObserver do
  @moduledoc "Monitor-owned terminal confirmation, shared by both tmux servers."
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, Repo, SessionClients, SessionSeen}

  def listings(opts) do
    external =
      Keyword.get(opts, :socket, Application.get_env(:foreman, :external_tmux_socket, "default"))

    board =
      Keyword.get(opts, :socket, Application.get_env(:foreman, :planning_tmux_socket, "foreman"))

    by_socket = Map.new(Enum.uniq([external, board]), &{&1, SessionClients.list(&1, opts)})
    %{"default" => by_socket[external], "board" => by_socket[board]}
  end

  def reconcile(history, opts, available? \\ true) do
    listings = Keyword.get_lazy(opts, :seen_listings, fn -> listings(opts) end)
    now = Keyword.get(opts, :now) || DateTime.utc_now()

    if available? and Enum.all?(listings, fn {_, result} -> match?({:ok, _}, result) end) do
      Repo.all(from s in AgentSession, where: is_nil(s.ended_at))
      |> Enum.reduce(history, fn row, history ->
        key = {row.id, row.tmux_server, row.pane_id, row.started_at}
        previous = Map.get(history, key, %{})
        {:ok, clients} = Map.fetch!(listings, row.tmux_server)
        confirmations = Map.get(previous, :seen_clients, %{})
        seconds = DateTime.to_unix(now)

        if SessionSeen.seen?(row.pane_id, clients, confirmations, false, seconds),
          do: AgentSessions.mark_seen(row.id, now: now, observed: row)

        current = SessionSeen.observe(row.pane_id, clients, confirmations, seconds)
        Map.put(history, key, Map.put(previous, :seen_clients, current))
      end)
    else
      Map.new(history, fn {key, value} ->
        reset =
          if Map.has_key?(value, :seen_clients),
            do: Map.update!(value, :seen_clients, &SessionSeen.reset/1),
            else: value

        {key, reset}
      end)
    end
  end
end
