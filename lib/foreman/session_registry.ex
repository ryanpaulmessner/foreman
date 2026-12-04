defmodule Foreman.SessionRegistry do
  @moduledoc "Named external sessions, independent of the ticket that a session asks about."
  import Ecto.Query
  alias Foreman.Repo

  def reconcile(opts \\ []) do
    case reconcile(%{}, opts) do
      {:ok, _history} -> :ok
      error -> error
    end
  end

  @doc """
  One tick against the external server. `:registry` (from `read/0`) and `:panes` (its
  listing) let `Foreman.Sessions.reconcile/2` read the rows before the listing it shares
  with the restart check; without them this reads both itself, in that order.
  """
  def reconcile(history, opts) do
    %{rows: rows, agents: agents} = Keyword.get_lazy(opts, :registry, &read/0)
    listing = Keyword.get_lazy(opts, :panes, fn -> Foreman.SessionTargets.list(opts) end)

    with {:ok, panes} <- listing do
      Foreman.AgentSessions.end_missing(agents, panes)
      history = Foreman.AgentSessions.observe_panes(agents, panes, history, opts)

      for row <- rows, not Foreman.SessionTargets.present?(panes, row.window) do
        {:ended, [save: :ended_at]} = Foreman.ExternalSession.step(:running, :pane_gone, %{})

        Repo.update_all(
          from(s in "sessions",
            where:
              s.id == ^row.id and s.window == ^row.window and s.last_seen_at == ^row.last_seen_at and
                is_nil(s.ended_at)
          ),
          set: [ended_at: DateTime.utc_now()]
        )
      end

      {:ok, history}
    end
  end

  @doc "The live rows a tick checks, read before its pane listing: a later claim is never ended."
  def read do
    %{
      rows:
        Repo.all(
          from s in "sessions",
            where: is_nil(s.ended_at),
            select: %{id: s.id, window: s.window, last_seen_at: s.last_seen_at}
        ),
      agents: Foreman.AgentSessions.live_default()
    }
  end

  def valid?(attrs) do
    text?(attrs["name"]) and text?(attrs["pane"]) and
      Regex.match?(~r/\A%\d+\z/, attrs["pane"]) and
      text?(attrs["workdir"]) and Path.type(attrs["workdir"]) == :absolute and
      attrs["harness"] in ["claude", "pi"] and (is_nil(attrs["parent"]) or text?(attrs["parent"]))
  end

  def register(attrs) do
    if valid?(attrs) do
      Repo.transaction(fn ->
        name = attrs["name"]

        Foreman.AgentSessions.lock(name)
        agent = Foreman.AgentSessions.register(attrs)

        query =
          from s in "sessions",
            where:
              s.repo_key == "__foreman__" and s.bead_id == "registered" and
                fragment("?->>'session'", s.details) == ^name

        now = DateTime.utc_now()

        fields = %{
          window: attrs["pane"],
          details: %{
            "session" => name,
            "harness" => attrs["harness"],
            "workdir" => attrs["workdir"]
          },
          last_seen_at: now,
          ended_at: nil,
          agent_session_id: Ecto.UUID.dump!(agent.id)
        }

        existing = Repo.one(from s in query, select: %{id: s.id, ended_at: s.ended_at})
        state = if existing && existing.ended_at, do: :ended, else: :running
        {:running, [save: :registration]} = Foreman.ExternalSession.step(state, :register, %{})

        case existing do
          nil ->
            Repo.insert_all("sessions", [
              Map.merge(fields, %{repo_key: "__foreman__", bead_id: "registered", started_at: now})
            ])

          _ ->
            Repo.update_all(query, set: Map.to_list(fields))
        end

        %{name: name, pane: attrs["pane"], id: agent.id}
      end)
    else
      {:error, :invalid_session}
    end
  end

  defp text?(value),
    do:
      is_binary(value) and String.trim(value) != "" and byte_size(value) <= 4096 and
        not String.contains?(value, <<0>>)
end
