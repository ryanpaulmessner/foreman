defmodule Foreman.SessionReport do
  @moduledoc "Agent status reports, ordered per registered session."
  alias Foreman.{AgentSessions, Repo}

  @doc "Validate and apply a report and its cards atomically. Returns {:ok, response} or {:error, reason}."
  def accept(request) do
    if valid?(request) do
      case Repo.transaction(fn -> accept_locked(request) end) do
        {:ok, result} -> result
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :invalid_report}
    end
  end

  defp accept_locked(request) do
    case AgentSessions.live_by_name(request["session"]) do
      nil ->
        {:error, :unknown_session}

      %{harness: harness} when harness not in ["claude", "pi"] ->
        {:error, :unsupported_harness}

      observed ->
        if observed.project, do: Foreman.SessionWaiting.lock(observed.project)
        AgentSessions.lock(observed.name)
        row = AgentSessions.live_by_name(observed.name)

        if row &&
             {row.id, row.project, row.ticket} ==
               {observed.id, observed.project, observed.ticket} do
          apply_report(row, request)
        else
          {:error, :session_changed}
        end
    end
  end

  defp apply_report(row, request) do
    started = start_time(request["started_at"])
    order = compare_start(started, row.report_started_at)

    if order == :lt or
         (order == :eq and is_integer(row.report_seq) and request["seq"] <= row.report_seq) do
      {:ok, %{state: row.state, id: row.id, ignored: true}}
    else
      store_report(row, request, started)
    end
  end

  defp compare_start(nil, nil), do: :eq
  defp compare_start(nil, _), do: :lt
  defp compare_start(_, nil), do: :gt
  defp compare_start(a, b), do: DateTime.compare(a, b)

  defp start_time(nil), do: nil

  defp start_time(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, time, 0} -> DateTime.from_unix!(DateTime.to_unix(time, :microsecond), :microsecond)
      _ -> :invalid
    end
  end

  defp start_time(_), do: :invalid

  defp valid_start?(request) do
    case start_time(request["started_at"]) do
      nil -> true
      :invalid -> false
      time -> DateTime.compare(time, DateTime.utc_now()) != :gt
    end
  end

  defp store_report(row, request, started) do
    case Foreman.SessionWaiting.report(row, request["state"], request["kind"]) do
      :ok -> :ok
      {:error, reason} -> Repo.rollback(reason)
    end

    clear =
      case row.state do
        "waiting.permission" -> [:prompt_cleared]
        "waiting.question" -> [:last_card_closed]
        "waiting.usage_limit" -> [:output_changed]
        _ -> []
      end

    events =
      case {request["state"], request["kind"]} do
        {"idle", _} -> [:output_changed, :quiet]
        {"working", _} -> [:output_changed]
        {"waiting", "permission"} -> [:permission_prompt]
        {"waiting", "question"} -> [:asked]
        {"waiting", "usage_limit"} -> [:usage_limit]
      end

    target =
      if request["state"] == "waiting", do: "waiting." <> request["kind"], else: request["state"]

    events = if row.state == target, do: [], else: clear ++ events

    row =
      Enum.reduce(events, row, fn event, row ->
        {:ok, row, _} = AgentSessions.fire(row, event)
        row
      end)

    row =
      row
      |> Ecto.Changeset.change(
        report_state: target,
        report_seq: request["seq"],
        report_at: DateTime.utc_now(),
        report_started_at: started,
        status_signal: "report",
        status_rule: nil
      )
      |> Repo.update!()

    Foreman.Events.broadcast(:sessions_changed, row.id)
    {:ok, %{state: row.state, id: row.id}}
  end

  def valid?(request) do
    valid_start?(request) and is_binary(request["session"]) and
      String.trim(request["session"]) != "" and
      is_integer(request["seq"]) and request["seq"] >= 0 and
      request["seq"] <= 9_223_372_036_854_775_807 and
      case {request["state"], request["kind"]} do
        {state, nil} when state in ["working", "idle"] -> true
        {"waiting", kind} when kind in ["question", "permission", "usage_limit"] -> true
        _ -> false
      end
  end
end
