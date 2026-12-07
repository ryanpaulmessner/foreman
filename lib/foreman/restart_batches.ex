defmodule Foreman.RestartBatches do
  @moduledoc """
  The stored restart batch (spec decisions 3 and 6). `restart/3` ends the sessions of one
  tmux restart with the reason `restart` and records them in the open batch, with the
  default checks; the Sessions page reads `current/1`, `check/3`, `resume/1` and
  `dismiss/1`. The runner (`Foreman.RestartResume`) reads `resuming/0` and writes each
  row's result with `start_row/3`, `skip_row/2`, `finish_row/4` and `settle/1`.

  The state of a batch is owned by `Foreman.RestartBatch` and the result of a row by
  `Foreman.RestartBatchRow`. Nothing here starts a session: `start_row/3` only records,
  before the launch, that the runner is about to start one. Every write locks the batch
  row, so the runner, the monitor's restart step and the page never interleave.
  """
  import Ecto.Query
  alias Foreman.{AgentSessions, RestartBatch, RestartBatchRecord, RestartBatchRow, Repo}
  alias Foreman.RestartBatchRowRecord, as: Row

  @day 86_400
  @kind_order %{"main_coordinator" => 0, "epic_coordinator" => 1, "build" => 2}

  @doc """
  Ends each live row (read before the tmux listing) with the reason `restart` and adds the
  rows that ended to the open batch, in one transaction. A row that changed since it was
  read (claimed again, already ended) is left alone. Returns `{:ok, batch}`, or
  `{:ok, nil}` when no row ended.
  """
  def restart(rows, socket, at) do
    Repo.transaction(fn ->
      ended =
        rows
        |> Enum.sort_by(& &1.name)
        |> Enum.flat_map(fn row ->
          case AgentSessions.end_in_restart(row, at) do
            {:ok, before} -> [entry(before, at)]
            :unchanged -> []
          end
        end)

      if ended == [], do: nil, else: offer(ended, socket, at)
    end)
  end

  defp offer(entries, socket, at) do
    open = open_batch(lock: true)

    batch =
      case RestartBatch.step(RestartBatch.load(open), :restart, %{}) do
        {:offered, [create: :batch, add: :rows]} ->
          Repo.insert!(%RestartBatchRecord{
            state: RestartBatch.dump(:offered),
            restarted_at: at,
            tmux_socket: socket
          })

        {:offered, [add: :rows]} ->
          open
          |> Ecto.Changeset.change(
            restarted_at: at,
            tmux_socket: sockets(open.tmux_socket, socket)
          )
          |> Repo.update!()

        {:interrupted, [offer: :batch]} ->
          open |> Ecto.Changeset.change(state: RestartBatch.dump(:interrupted)) |> Repo.update!()
          {:offered, _} = RestartBatch.step(:none, :restart, %{})

          Repo.insert!(%RestartBatchRecord{
            state: RestartBatch.dump(:offered),
            restarted_at: at,
            tmux_socket: socket
          })
      end

    Repo.insert_all(
      Row,
      Enum.map(entries, &Map.put(&1, :batch_id, batch.id)),
      on_conflict: :nothing,
      conflict_target: [:batch_id, :session_id]
    )

    changed(batch)
    batch
  end

  defp sockets(old, new),
    do: old |> String.split(",") |> Kernel.++([new]) |> Enum.uniq() |> Enum.join(",")

  # The default check (spec decision 3): a session that cannot resume gets no checkbox
  # and the board's reason; a paid model or more than 24 h idle is not checked.
  defp entry(before, at) do
    resumable = AgentSessions.resumable?(before)
    {result, [write: :row]} = RestartBatchRow.step(:none, :offer, %{resumable: resumable})

    reason =
      cond do
        not resumable -> Foreman.SessionControls.resume_reason(before)
        paid_model?(before) -> "paid_model"
        idle_day?(before, at) -> "idle"
        true -> nil
      end

    %{
      session_id: before.id,
      result: RestartBatchRow.dump(result),
      checked: resumable and is_nil(reason),
      reason: reason
    }
  end

  @doc """
  Whether a session's stored model bills as API usage. Today that is a Pi session on a
  Claude Opus model (Ryan's rule on Pi billing); Claude Code sessions use the plan.
  """
  def paid_model?(%{harness: "pi", model: model}) when is_binary(model),
    do: Regex.match?(~r/\A(?:anthropic\/)?claude-opus-/, model)

  def paid_model?(_), do: false

  defp idle_day?(%{state: "idle", state_at: %DateTime{} = since}, at),
    do: DateTime.diff(at, since, :second) > @day

  defp idle_day?(_, _), do: false

  @doc """
  The open batch with its rows, or nil. Closes an unused batch after 24 h first (`:now`
  injects the clock), as `Foreman.AgentSessions.pinned/1` prunes expired pins on read.
  """
  def current(opts \\ []) do
    expire(Keyword.get(opts, :now) || DateTime.utc_now())

    case open_batch() do
      nil -> nil
      batch -> %{batch | rows: rows(batch)}
    end
  end

  @doc "Steps every open batch with `expire`; 24 h after its restart it closes."
  def expire(now) do
    for batch <- Repo.all(from b in RestartBatchRecord, where: b.state in ^open_states()) do
      from = RestartBatch.load(batch)
      {to, []} = RestartBatch.step(from, :expire, %{restarted_at: batch.restarted_at, now: now})

      if to != from do
        {count, _} =
          Repo.update_all(
            from(b in RestartBatchRecord, where: b.id == ^batch.id and b.state == ^batch.state),
            set: [state: RestartBatch.dump(to)]
          )

        if count == 1, do: changed(batch)
      end
    end

    :ok
  end

  @doc "A batch's rows with their sessions: the main coordinator, other coordinators, then builds."
  def rows(%{id: id}) do
    Repo.all(from r in Row, where: r.batch_id == ^id, preload: :session)
    |> Enum.sort_by(&{Map.get(@kind_order, &1.session.kind, 3), &1.session.name})
  end

  @doc "Checks or unchecks a waiting row while its batch is offered."
  def check(batch_id, session_id, checked) when is_boolean(checked) do
    transact(batch_id, fn batch ->
      with {_, [write: :check]} <- RestartBatch.step(RestartBatch.load(batch), :check, %{}),
           %Row{} = row <- locked_row(batch.id, session_id),
           {_, [write: :check]} <- RestartBatchRow.step(RestartBatchRow.load(row), :check, %{}) do
        row = row |> Ecto.Changeset.change(checked: checked) |> Repo.update!()
        changed(batch)
        {:ok, row}
      else
        nil -> {:error, :not_found}
        {:error, _} = error -> error
      end
    end)
  end

  @doc """
  Ryan pressed Resume: an offered batch with one or more checked rows starts resuming.
  The runner starts the checked rows from here on; nothing started before this.
  """
  def resume(batch_id) do
    transact(batch_id, fn batch ->
      checked =
        Repo.aggregate(
          from(r in Row, where: r.batch_id == ^batch.id and r.checked and r.result == "waiting"),
          :count
        )

      case RestartBatch.step(RestartBatch.load(batch), :resume, %{checked: checked}) do
        {:resuming, [start: :rows]} ->
          batch =
            batch
            |> Ecto.Changeset.change(state: RestartBatch.dump(:resuming))
            |> Repo.update!()

          changed(batch)
          {:ok, batch}

        error ->
          error
      end
    end)
  end

  @doc "The batch that is resuming, with its rows in resume order, or nil."
  def resuming do
    case Repo.one(from b in RestartBatchRecord, where: b.state == ^RestartBatch.dump(:resuming)) do
      nil -> nil
      batch -> %{batch | rows: rows(batch)}
    end
  end

  @doc """
  Records that the runner starts `session_id` now: a checked waiting row of a resuming
  batch becomes `starting`, with `started_at`. Refused when the batch is not resuming,
  another row is starting, or the row is not checked and waiting, so a row starts at
  most one time and at most one row is starting. Commit this before the launch: after a
  board restart a starting row is never started again.

  `AgentSessions.end_in_restart/2` clears the old server's pane id; a row ended before
  that change can still hold one, which a new server can list again for another pane, so
  it is cleared here too, or the resume would refuse with `:still_open`.
  """
  def start_row(batch_id, session_id, %DateTime{} = now) do
    transact(batch_id, fn batch ->
      with :ok <- resuming?(batch),
           false <- starting?(batch) && {:error, :busy},
           %Row{checked: true} = row <- locked_row(batch.id, session_id) || {:error, :not_found},
           {:starting, []} <- RestartBatchRow.step(RestartBatchRow.load(row), :start, %{}) do
        row =
          row
          |> Ecto.Changeset.change(result: RestartBatchRow.dump(:starting), started_at: now)
          |> Repo.update!()

        AgentSessions.forget_restart_pane(row.session_id)
        changed(batch)
        {:ok, row}
      else
        %Row{checked: false} -> {:error, :unchecked}
        {:error, _} = error -> error
      end
    end)
  end

  @doc "A checked waiting row whose session runs already: `Skipped: already running`."
  def skip_row(batch_id, session_id),
    do: finish_row(batch_id, session_id, :already_running, nil)

  @doc """
  Writes a row's result with a row event (`already_running` from waiting; `live`,
  `failed`, `timeout` or `pin_unconfirmed` from starting) and `reason`, then steps the
  batch with `row_finished`: it stays resuming while checked rows wait, else it is done.
  Returns `{:ok, batch}`, or `{:error, :unchanged}` when the row is not in a state the
  event leaves.
  """
  def finish_row(batch_id, session_id, event, reason) do
    transact(batch_id, fn batch ->
      with :ok <- resuming?(batch),
           %Row{} = row <- locked_row(batch.id, session_id) || {:error, :not_found},
           was = RestartBatchRow.load(row),
           {to, []} when to != was <- RestartBatchRow.step(was, event, %{}) do
        row
        |> Ecto.Changeset.change(result: RestartBatchRow.dump(to), reason: reason)
        |> Repo.update!()

        {:ok, row_finished(batch)}
      else
        {_, []} -> {:error, :unchanged}
        {:error, _} = error -> error
      end
    end)
  end

  @doc """
  A resuming batch with no row starting and no checked row waiting is done (a board
  restart after the last row's result was written). Returns `{:ok, batch}`.
  """
  def settle(batch_id) do
    transact(batch_id, fn batch ->
      with :ok <- resuming?(batch),
           false <- starting?(batch) && {:error, :busy} do
        {:ok, row_finished(batch)}
      end
    end)
  end

  defp row_finished(batch) do
    rows_left =
      Repo.exists?(
        from r in Row, where: r.batch_id == ^batch.id and r.checked and r.result == "waiting"
      )

    batch =
      case RestartBatch.step(:resuming, :row_finished, %{rows_left: rows_left}) do
        {:resuming, [start: :next]} ->
          batch

        {:done, []} ->
          batch |> Ecto.Changeset.change(state: RestartBatch.dump(:done)) |> Repo.update!()
      end

    changed(batch)
    batch
  end

  defp resuming?(batch),
    do: if(RestartBatch.load(batch) == :resuming, do: :ok, else: {:error, :not_resuming})

  defp starting?(batch),
    do:
      Repo.exists?(
        from r in Row,
          where: r.batch_id == ^batch.id and r.result == ^RestartBatchRow.dump(:starting)
      )

  @doc "Dismiss: the banner closes; the sessions keep their own Resume button."
  def dismiss(batch_id) do
    transact(batch_id, fn batch ->
      case RestartBatch.step(RestartBatch.load(batch), :dismiss, %{}) do
        {:dismissed, []} ->
          batch =
            batch
            |> Ecto.Changeset.change(state: RestartBatch.dump(:dismissed))
            |> Repo.update!()

          changed(batch)
          {:ok, batch}

        error ->
          error
      end
    end)
  end

  defp transact(batch_id, fun) do
    Repo.transaction(fn ->
      case Repo.one(from b in RestartBatchRecord, where: b.id == ^batch_id, lock: "FOR UPDATE") do
        nil ->
          {:error, :not_found}

        batch ->
          case fun.(batch) do
            {:ok, result} -> {:ok, result}
            error -> Repo.rollback(error)
          end
      end
    end)
    |> case do
      {:ok, {:ok, result}} -> {:ok, result}
      {:ok, error} -> error
      {:error, error} -> error
    end
  end

  defp locked_row(batch_id, session_id) do
    case Ecto.UUID.cast(session_id) do
      {:ok, id} ->
        Repo.one(
          from r in Row,
            where: r.batch_id == ^batch_id and r.session_id == ^id,
            lock: "FOR UPDATE"
        )

      :error ->
        nil
    end
  end

  defp open_batch(opts \\ []) do
    query = from b in RestartBatchRecord, where: b.state in ^open_states()
    query = if opts[:lock], do: lock(query, "FOR UPDATE"), else: query
    Repo.one(query)
  end

  defp open_states, do: Enum.map(RestartBatch.__fsm__(:groups).open, &RestartBatch.dump/1)

  defp changed(batch),
    do: Foreman.Events.broadcast(:sessions_changed, "restart-batch-#{batch.id}")
end
