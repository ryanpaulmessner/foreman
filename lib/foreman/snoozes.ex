defmodule Foreman.Snoozes do
  @moduledoc "Durable snoozes for cards and sessions."
  import Ecto.Query
  alias Foreman.{Repo, Requests, Snooze, SnoozeRecord}

  def timezone do
    case Foreman.RuntimeState.config() do
      %{config: %{"board" => board}} -> board["timezone"] || "America/Chicago"
      _ -> "America/Chicago"
    end
  end

  @doc "The three presets in the board's timezone, excluding times less than 15 minutes away."
  def choices(now, timezone) do
    today = now |> DateTime.shift_zone!(timezone) |> DateTime.to_date()

    [
      %{key: "hour", label: "1 hour", until: DateTime.add(now, 3600)},
      %{key: "tonight", label: "Tonight", until: local_time(today, ~T[19:00:00], timezone)},
      %{
        key: "tomorrow",
        label: "Tomorrow",
        until: local_time(Date.add(today, 1), ~T[09:00:00], timezone)
      }
    ]
    |> Enum.filter(&(DateTime.diff(&1.until, now) >= 900))
  end

  defp local_time(date, time, timezone) do
    date |> DateTime.new!(time, timezone) |> DateTime.shift_zone!("Etc/UTC")
  end

  def put(type, id, until, opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)

    with {:ok, id} <- Ecto.UUID.cast(id),
         true <- type in ["card", "session"] and match?(%DateTime{}, until),
         true <- DateTime.diff(until, now) >= 900 do
      Repo.transaction(fn ->
        lock_subject(type, id)
        unless eligible?(type, id), do: Repo.rollback(:not_pending)
        row = open(type, id) || %SnoozeRecord{subject_type: type, subject_id: id}
        state = if row.id, do: :snoozed, else: :new
        {:snoozed, [save: :until]} = Snooze.step(state, :pick, %{})

        row =
          row
          |> Ecto.Changeset.change(state: "snoozed", until: storage_time(until))
          |> Repo.insert_or_update!()

        broadcast(type, id)
        row
      end)
    else
      _ -> {:error, :invalid}
    end
  end

  @doc """
  Wake, close or keep the open snooze of `type`/`id`. `event` is `:wake` (Wake or Undo),
  `:tick` (the clock; needs `now:`), `:changed` (an early wake) or `:closed`. A subject that
  is no longer open ends its snooze instead; a session that already waits on Ryan wakes
  early on a tick, so a write that skipped the lifecycle hook still cannot hide it.
  """
  def wake(type, id, event \\ :wake, opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)

    with {:ok, id} <- Ecto.UUID.cast(id), true <- type in ["card", "session"] do
      Repo.transaction(fn ->
        lock_subject(type, id)

        case open(type, id) do
          nil ->
            nil

          row ->
            if opts[:expected] && opts[:expected] != {row.id, row.until},
              do: Repo.rollback(:stale)

            event =
              cond do
                not open_subject?(type, id) -> :closed
                event == :tick and type == "session" and waiting_session?(id) -> :changed
                true -> event
              end

            payload = if event == :tick, do: {:tick, %{now: now}}, else: event

            case Snooze.step(:snoozed, payload, row) do
              {:woke, [wake: reason]} ->
                row =
                  row
                  |> Ecto.Changeset.change(
                    state: "woke",
                    woke_reason: to_string(reason),
                    woke_at: storage_time(now)
                  )
                  |> Repo.update!()

                broadcast(type, id)
                row

              {:ended, [save: :ended]} ->
                # The end of the subject broadcasts its own change.
                row |> Ecto.Changeset.change(state: "ended") |> Repo.update!()

              {:snoozed, []} ->
                row

              {:error, _} ->
                Repo.rollback(:invalid)
            end
        end
      end)
    else
      _ -> {:error, :invalid}
    end
  end

  @doc "Read persisted snoozes and wake overdue subjects using the supplied clock."
  def reconcile(opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)

    Repo.all(from s in SnoozeRecord, where: s.state == "snoozed")
    |> Enum.filter(&(&1.subject_type == "card" or session_due?(&1, now)))
    |> Enum.each(&wake(&1.subject_type, &1.subject_id, :tick, Keyword.put(opts, :now, now)))

    :ok
  end

  # The tick locks a session row only when its snooze will change: the time came, or the
  # session waits on Ryan or ended by a write that skipped the lifecycle hook.
  defp session_due?(snooze, now) do
    DateTime.compare(now, snooze.until) != :lt or
      not match?(
        %{ended_at: nil, state: state} when state in ["starting", "working", "idle"],
        Repo.get(Foreman.AgentSession, snooze.subject_id)
      )
  end

  @doc "Earliest wake time when every card in a session is snoozed."
  def until_for_cards([]), do: nil

  def until_for_cards(ids) do
    times =
      Repo.all(
        from s in SnoozeRecord,
          where: s.subject_type == "card" and s.subject_id in ^ids and s.state == "snoozed",
          select: s.until
      )

    if length(times) == length(ids), do: Enum.min(times, DateTime), else: nil
  end

  @doc "When an open session snooze ends, or nil."
  def session_until(id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} ->
        Repo.one(
          from s in SnoozeRecord,
            where: s.subject_type == "session" and s.subject_id == ^id and s.state == "snoozed",
            select: s.until
        )

      :error ->
        nil
    end
  end

  @doc "When the session's latest snooze woke, or nil (sessions-polish decision 8)."
  def session_woke_at(id) do
    Repo.one(
      from s in SnoozeRecord,
        where: s.subject_type == "session" and s.subject_id == ^id and s.state == "woke",
        select: max(s.woke_at)
    )
  end

  @doc "Open session snoozes keyed by session id, read once for a whole page."
  def session_untils do
    Repo.all(
      from s in SnoozeRecord,
        where: s.subject_type == "session" and s.state == "snoozed",
        select: {s.subject_id, s.until}
    )
    |> Map.new()
  end

  @doc "Pending cards in the folded snoozed group."
  def cards do
    Repo.all(
      from s in SnoozeRecord,
        join: r in Foreman.Requests.Request,
        on: r.id == s.subject_id,
        where: s.subject_type == "card" and s.state == "snoozed" and r.state == "pending",
        order_by: [s.until, s.id],
        select: {r, s}
    )
    |> Enum.map(fn {request, snooze} -> %{id: request.id, request: request, snooze: snooze} end)
  end

  @doc "Latest durable wake identity for each card, including already delivered wakes."
  def latest_wakes(ids) do
    Repo.all(
      from s in SnoozeRecord,
        where: s.subject_type == "card" and s.subject_id in ^ids and s.state == "woke",
        distinct: s.subject_id,
        order_by: [s.subject_id, desc: s.id]
    )
    |> Map.new(&{&1.subject_id, &1})
  end

  @doc "Claim the native notification before posting, so restarts cannot post it again."
  def claim_os_notification(id) do
    result =
      Repo.transaction(fn ->
        case Repo.get(SnoozeRecord, id) do
          %{subject_type: "card", subject_id: card_id} ->
            lock_subject("card", card_id)
            latest = latest_wakes([card_id])[card_id]

            if (open_subject?("card", card_id) and is_nil(open("card", card_id)) and latest) &&
                 latest.id == id do
              {count, _} =
                Repo.update_all(
                  from(s in SnoozeRecord,
                    where: s.id == ^id and s.state == "woke" and is_nil(s.os_notified_at)
                  ),
                  set: [os_notified_at: DateTime.utc_now()]
                )

              count == 1
            else
              false
            end

          _ ->
            false
        end
      end)

    result == {:ok, true}
  end

  def wake_title(request) do
    {_, fallback} = Foreman.OsNotifications.message(request)

    question =
      request.facts["question"] || get_in(request.facts, ["questions", Access.at(0), "question"]) ||
        fallback

    "Back from snooze: " <> question
  end

  def open(type, id),
    do: Repo.get_by(SnoozeRecord, subject_type: type, subject_id: id, state: "snoozed")

  defp storage_time(time),
    do: time |> DateTime.to_unix(:microsecond) |> DateTime.from_unix!(:microsecond)

  defp lock_subject("card", id) do
    case Requests.get(id) do
      nil -> Repo.rollback(:not_found)
      request -> Foreman.SessionWaiting.lock(request.repo_key)
    end
  end

  defp lock_subject("session", id) do
    Repo.one(from s in Foreman.AgentSession, where: s.id == ^id, lock: "FOR UPDATE") ||
      Repo.rollback(:not_found)
  end

  defp open_subject?("card", id), do: match?(%{state: "pending"}, Requests.get(id))

  defp open_subject?("session", id),
    do: match?(%{ended_at: nil}, Repo.get(Foreman.AgentSession, id))

  defp eligible?("card", id), do: open_subject?("card", id)

  # sessions-polish decision 6: Working, Done or Idle only. A session that waits on Ryan
  # (a waiting state or any open card) is snoozed through its card instead.
  defp eligible?("session", id) do
    case Repo.get(Foreman.AgentSession, id) do
      %{state: state, ended_at: nil} when state in ["starting", "working", "idle"] ->
        not Repo.exists?(
          from r in Requests.Request, where: r.agent_session_id == ^id and r.state == "pending"
        )

      _ ->
        false
    end
  end

  defp waiting_session?(id) do
    case Repo.get(Foreman.AgentSession, id) do
      %{state: "waiting." <> _} -> true
      _ -> false
    end
  end

  defp broadcast("session", id), do: Foreman.Events.broadcast(:sessions_changed, id)
  defp broadcast(_card, id), do: Foreman.Events.broadcast(:requests_changed, id)
end
