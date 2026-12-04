defmodule Foreman.TmuxServers do
  @moduledoc """
  The start time the board last saw for each tmux socket (spec decision 2). tmux gives it
  as `\#{start_time}` in the monitor's pane and window listings, so reading it costs no
  extra tmux command.
  """
  import Ecto.Query
  alias Foreman.Repo

  @doc "The start time last seen for `socket`, or nil."
  def started_at(socket) do
    case Repo.one(from s in "tmux_servers", where: s.socket == ^socket, select: s.started_at) do
      nil -> nil
      at -> at |> DateTime.from_naive!("Etc/UTC") |> DateTime.truncate(:second)
    end
  end

  @doc """
  Records the start time seen now and compares it with the stored one: `:first` when the
  board has none yet, `:new` when it is later (a new server), else `:same`.
  """
  def seen(socket, %DateTime{} = started) do
    stored = started_at(socket)

    if is_nil(stored) or DateTime.compare(started, stored) != :eq do
      naive = started |> DateTime.to_naive() |> NaiveDateTime.add(0, :microsecond)

      Repo.insert_all("tmux_servers", [%{socket: socket, started_at: naive}],
        on_conflict: [set: [started_at: naive]],
        conflict_target: :socket
      )
    end

    cond do
      is_nil(stored) -> :first
      DateTime.compare(started, stored) == :gt -> :new
      true -> :same
    end
  end
end
