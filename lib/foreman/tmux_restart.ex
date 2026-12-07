defmodule Foreman.TmuxRestart do
  @moduledoc """
  Restart detection in the monitor tick (spec decision 2). It reads the tick's own pane and
  window listings, so it adds no tmux command. For each socket:

  - a listing whose server start time is later than the one the board last saw is a new
    server: every live row on that socket that was claimed before the server started ends
    with the reason `restart`, also a row whose old pane id is listed again. A board row
    whose window, tagged with its id, is on the new server is not ended: its launch or
    resume started that server;
  - no server (the listing the code reads as empty) with two or more live rows is a
    restart; with one row it is not (tmux exits when its last window closes), and the
    usual pane-gone step ends that row;
  - a tmux error or an unreadable listing ends nothing and stores nothing.

  All rows that end this way in one tick form one batch (`Foreman.RestartBatches`).
  """
  import Ecto.Query
  alias Foreman.{AgentSession, PlanningSession, Repo, RestartBatches, SessionTargets}

  @doc """
  The live rows a tick checks, read before its listings. A board session that has no
  tmux window yet (a launch in progress) is left out: the usual steps do not end it either.
  """
  def live_rows do
    Repo.all(
      from s in AgentSession,
        left_join: p in PlanningSession,
        on: p.agent_session_id == s.id,
        where:
          is_nil(s.ended_at) and
            (s.tmux_server != "board" or is_nil(p.session_id) or not is_nil(p.window)),
        distinct: true,
        select: s
    )
  end

  @doc """
  `listings` maps a socket to its `{:ok, rows} | {:error, reason}` listing from this tick;
  `rows` are `live_rows/0`, read before the listings. Ends the rows of each restarted
  socket in one batch and returns the ids of the rows that ended. Options: `:now` (the
  restart time) and `:socket` (as the listings use it).
  """
  def check(listings, rows, opts) do
    restarted =
      Enum.flat_map(listings, fn {socket, listing} ->
        on_socket = Enum.filter(rows, &(socket(&1, opts) == socket))

        case restarted(socket, listing, on_socket) do
          [] -> []
          ended -> [{socket, ended}]
        end
      end)

    if restarted == [] do
      MapSet.new()
    else
      candidates = Enum.flat_map(restarted, &elem(&1, 1))

      {:ok, _batch} =
        RestartBatches.restart(
          candidates,
          Enum.map_join(restarted, ",", &elem(&1, 0)),
          Keyword.get(opts, :now) || DateTime.utc_now()
        )

      ids = Enum.map(candidates, & &1.id)

      Repo.all(
        from s in AgentSession, where: s.id in ^ids and not is_nil(s.ended_at), select: s.id
      )
      |> MapSet.new()
    end
  end

  defp restarted(_socket, {:ok, []}, [_, _ | _] = rows), do: rows
  defp restarted(_socket, {:ok, []}, _rows), do: []

  defp restarted(socket, {:ok, listing}, rows) do
    with %DateTime{} = started <- SessionTargets.server_started(listing),
         :new <- Foreman.TmuxServers.seen(socket, started) do
      tagged = MapSet.new(listing, &(Map.get(&1, :identity) || Map.get(&1, :tag)))

      Enum.filter(
        rows,
        &(claimed_before?(&1, started) and not MapSet.member?(tagged, &1.id))
      )
    else
      _ -> []
    end
  end

  defp restarted(_socket, _error, _rows), do: []

  # Every claim (registration, dispatch, board launch, resume) sets `last_seen_at`.
  defp claimed_before?(row, at),
    do: DateTime.compare(row.last_seen_at || row.started_at, at) == :lt

  @doc "The tmux socket a row lives on: board rows on the planning socket, others on the external one."
  def socket(%{tmux_server: "board"}, opts), do: planning_socket(opts)
  def socket(_row, opts), do: external_socket(opts)

  def planning_socket(opts),
    do:
      Keyword.get(opts, :socket, Application.get_env(:foreman, :planning_tmux_socket, "foreman"))

  def external_socket(opts),
    do:
      Keyword.get(opts, :socket, Application.get_env(:foreman, :external_tmux_socket, "default"))
end
