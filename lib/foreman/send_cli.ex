defmodule Foreman.SendCLI do
  @moduledoc """
  `foreman send <session> <text> [--timeout <s>] [--wait]` (safe-send spec, decision 7).

  The command asks the board to queue the message, then polls until the message has an end
  state (`Foreman.SendWait`). It never types and never calls tmux: only the board's queue
  types. Delivery is confirmed like a group A command (the same request id is resent after
  a reply timeout) but never spooled: a replay later would type a message that nobody waits
  for. Exit codes: the CLI spec's codes for the delivery, then one code per end state.
  """
  alias Foreman.{CLITransport, SendWait}

  @state_codes %{
    "sent_started" => 0,
    "sent_not_started" => 11,
    "not_entered" => 12,
    "expired" => 13,
    "session_ended" => 14,
    "failed_while_typing" => 15,
    "cancelled" => 16
  }
  # The queue's longest steps after the hold time: a typing attempt (60 s) and the start
  # watch (10 s), plus margin for the board's own tick.
  @settle_ms 85_000

  def state_codes, do: @state_codes

  def run(request, json?, opts) do
    started = now(opts)
    opts = Keyword.put(opts, :spool, fn _ -> :error end)
    {_code, body} = CLITransport.deliver(request, opts)

    if body["kind"] == "saved" and body["note_id"] do
      data = %{
        now: now(opts),
        deadline: started + request["timeout"] * 1_000 + @settle_ms,
        last_ok_at: now(opts),
        wait: request["wait"] == true,
        json: json?
      }

      watch(request, Map.put(body, "request_id", request["request_id"]), :message, data, opts)
    else
      finish(delivery_failure(request, body), json?)
    end
  end

  defp watch(request, accepted, state, data, opts) do
    body = poll(accepted["note_id"], opts)
    data = %{data | now: now(opts)}
    data = if body["kind"] in [nil, "saved"], do: %{data | last_ok_at: data.now}, else: data

    case SendWait.step(state, {:status, body}, data) do
      {:finished, [reply: reply]} ->
        finish(result(reply, request, accepted, body), data.json)

      {next, [poll: :again]} ->
        next = if next == :stay, do: state, else: next
        interval = if next == :target, do: 2_000, else: 500
        Keyword.get(opts, :sleep, &Process.sleep/1).(Keyword.get(opts, :poll_interval, interval))
        watch(request, accepted, next, data, opts)
    end
  end

  defp poll(note_id, opts) do
    {_, body} =
      CLITransport.deliver(
        %{"action" => "send_status", "note_id" => note_id, "request_id" => Ecto.UUID.generate()},
        opts
      )

    body
  end

  defp result(:message, request, accepted, body),
    do: state_result(body["state"], request, accepted, body)

  defp result(:target, request, accepted, body) do
    result = state_result(body["state"], request, accepted, body)
    target = body["target"]

    line =
      case body["target_state"] do
        "ended" -> "#{target} has ended."
        "idle" -> "#{target} is idle."
        "waiting." <> kind -> "#{target} is waiting: #{String.replace(kind, "_", " ")}."
      end

    code =
      if body["target_state"] == "ended", do: @state_codes["session_ended"], else: result.code

    %{result | code: code, lines: result.lines ++ [line]}
  end

  defp result(:unknown, _request, accepted, body) do
    target = accepted["target"]

    message =
      "no end state: the board did not report one in time. " <>
        "The message may have been typed into #{target}."

    %{
      code: Foreman.CLI.result_code(%{"kind" => "unknown"}, 5),
      lines: [message],
      hint: "foreman session explain #{target}",
      body: payload(accepted, body, "unknown", message, "foreman session explain #{target}")
    }
  end

  defp result(:unavailable, _request, accepted, body) do
    target = accepted["target"]
    message = "the board stopped answering while #{target} worked on the message."
    hint = "foreman session explain #{target}"

    %{
      code: Foreman.CLI.result_code(%{"kind" => "unavailable"}, 10),
      lines: [message],
      hint: hint,
      body: payload(accepted, body, "unavailable", message, hint)
    }
  end

  defp result(:result, request, accepted, body) do
    message = body["message"] || "the board refused the status read"
    hint = body["hint"] || "foreman session explain #{accepted["target"]}"

    %{
      code: Foreman.CLI.result_code(body, 4),
      lines: [message],
      hint: hint,
      body: Map.merge(body, %{"request_id" => request["request_id"]})
    }
  end

  defp state_result(state, request, accepted, body) do
    target = accepted["target"]
    explain = "foreman session explain #{target}"
    again = ~s(foreman send #{target} "<text>" --timeout <seconds>)

    {message, hint} =
      case state do
        "sent_started" ->
          {"sent, started: #{target} started to work on it.", nil}

        "sent_not_started" ->
          {"sent, not started: the message was entered, but #{target} did not start to work on it within 10 s.",
           explain}

        "not_entered" ->
          {"not entered: #{target}'s prompt box had other text. The message is in the box without Enter.",
           explain}

        "expired" ->
          {"expired, nothing was typed: #{target} was not free to take it within #{request["timeout"]} s.",
           again}

        "session_ended" ->
          {"session ended, nothing was typed: #{target} ended before the message could be typed.",
           explain}

        "failed_while_typing" ->
          {"failed while typing: the board stopped while typing. The text may be in #{target}'s prompt box.",
           explain}

        "cancelled" ->
          {"cancelled, nothing was typed.", again}
      end

    %{
      code: Map.fetch!(@state_codes, state),
      lines: [message],
      hint: hint,
      body: payload(accepted, body, "saved", message, hint)
    }
  end

  defp payload(accepted, body, kind, message, hint) do
    Map.merge(Map.take(body, ~w(state target target_state target_state_at entered_at done_at)), %{
      "kind" => kind,
      "message" => message,
      "hint" => hint,
      "request_id" => accepted["request_id"],
      "note_id" => accepted["note_id"],
      "target" => accepted["target"]
    })
    |> Map.reject(fn {_, value} -> is_nil(value) end)
  end

  defp delivery_failure(request, body) do
    kind = body["kind"]

    message =
      case kind do
        "not_saved" ->
          "foreman unavailable; the board did not get the message. Nothing was queued or typed."

        "unknown" ->
          "message sent; no answer received. The board may have queued it."

        _ ->
          body["message"] || body["warning"] || "the board refused the message"
      end

    hint =
      case kind do
        "unknown" -> "foreman session explain #{request["target"]}"
        "not_saved" -> ~s(foreman send #{request["target"]} "<text>")
        "refused" -> "foreman help send"
        _ -> body["hint"] || "foreman help send"
      end

    %{
      code: Foreman.CLI.result_code(body, 10),
      error: true,
      lines: [message],
      hint: hint,
      body:
        Map.merge(body, %{
          "message" => message,
          "warning" => message,
          "hint" => hint,
          "request_id" => request["request_id"]
        })
    }
  end

  defp finish(result, true) do
    IO.puts(Jason.encode!(result.body))
    result.code
  end

  defp finish(%{error: true} = result, _json?) do
    Enum.each(result.lines, &IO.puts(:stderr, "error: " <> &1))
    IO.puts(:stderr, "hint: " <> result.hint)
    result.code
  end

  defp finish(result, _json?) do
    Enum.each(result.lines, &IO.puts/1)
    if result.hint, do: IO.puts(:stderr, "hint: " <> result.hint)
    result.code
  end

  defp now(opts),
    do: Keyword.get(opts, :monotonic_time, fn -> System.monotonic_time(:millisecond) end).()
end
