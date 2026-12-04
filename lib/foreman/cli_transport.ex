defmodule Foreman.CLITransport do
  @moduledoc """
  Bounded localhost HTTP, with a direct Postgres fallback. No local data files.

  Group A sends at most five identical requests: reply limits are 2, 4, 8,
  and 16 seconds, then the remaining 40-second budget less the 1.5-second
  spool reserve and 50 ms return reserve. Every limit is clipped to that
  remaining budget. Inconclusive attempts start at least 100 ms apart,
  including immediate failures. After the fifth failure, budget_ended
  starts spooling immediately; the CLI does not wait out unused time.
  Other command groups retain their existing limits and never resend.
  """
  @total_budget 40_000
  @spool_budget 1_500
  @return_budget 50
  @reply_limit 2_000
  @retry_interval 100

  def deliver(request, opts \\ []) do
    opts =
      if confirmed?(request) do
        clock = Keyword.get(opts, :clock, fn -> System.monotonic_time(:millisecond) end)
        opts |> Keyword.put(:clock, clock) |> Keyword.put(:deadline, clock.() + @total_budget)
      else
        opts
      end

    started = if opts[:deadline], do: opts[:clock].()
    {event, body} = classify(send_request(request, opts, @reply_limit))

    if event == :timed_out and confirmed?(request), do: pace(opts, started)

    {event, body} =
      if event in [:not_sent, :timed_out, :rejected] and
           (request["transient"] == true or
              request["action"] in ["show", "ls", "wait", "session_explain"]),
         do: {:not_queued, body},
         else: {event, body}

    advance(:sending, event, body, request, opts)
  end

  defp classify({:ok, %{status: 200, body: body}}) when is_map(body), do: {:accepted, body}

  defp classify({:ok, %{status: 409, body: %{"stage" => stage, "allowed" => allowed} = body}})
       when is_binary(stage) and is_list(allowed), do: {:conflict, body}

  defp classify({:ok, %{status: status, body: body}}) when status in [400, 404, 422],
    do:
      {:refused,
       Map.merge(
         if(is_map(body),
           do:
             Map.take(body, [
               "stage",
               "state",
               "next_command",
               "missing",
               "standing_answer",
               "message",
               "expected_bases"
             ]),
           else: %{}
         ),
         %{"warning" => "foreman refused command: #{error(body)}", "error" => error(body)}
       )}

  defp classify({:ok, %{status: status}}) when status in [401, 403],
    do: {:rejected, %{failure_kind: :token_rejected}}

  defp classify({:ok, %{status: 413}}), do: {:rejected, %{failure_kind: :too_large}}

  defp classify({:error, :token_unavailable}),
    do: {:not_sent, %{failure_kind: :token_missing}}

  defp classify({:error, :not_sent}), do: {:not_sent, %{}}

  defp classify({:error, %Req.TransportError{reason: reason}})
       when reason in [:econnrefused, :nxdomain, :enetunreach, :ehostunreach],
       do: {:not_sent, %{}}

  # A timeout or closed connection does not prove that no bytes were sent.
  defp classify(_), do: {:timed_out, %{}}

  defp advance(state, event, body, request, opts) do
    {next, [effect]} =
      Foreman.DeliveryMachine.step(state, event, %{confirmed: confirmed?(request)})

    case effect do
      {:reply, kind} ->
        {if(kind == :out_of_order, do: 3, else: 0), result(kind, body, request)}

      {:confirm, :request} ->
        confirm(request, opts, [4_000, 8_000, 16_000, @total_budget])

      {:persist, :request} ->
        persist = Keyword.get(opts, :spool, &spool(&1, opts))
        saved = bounded(fn -> persist.(request) end, remaining(opts), :error)
        result = if saved == :ok, do: :saved, else: :failed
        advance(next, result, body, request, opts)
    end
  end

  @doc "Whether a command uses confirmed delivery and group A exit codes."
  def confirmed?(request) do
    request["transient"] != true and request["request_kind"] != "session_waiting" and
      (request["action"] in ["ask", "ask_update", "withdraw", "card_reply", "answer"] or
         (request["action"] == "event" and request["kind"] == "epic"))
  end

  defp confirm(request, opts, []) do
    advance(:confirming, :budget_ended, %{}, request, opts)
  end

  defp confirm(request, opts, [reply_limit | rest]) do
    if remaining(opts) <= @spool_budget do
      advance(:confirming, :budget_ended, %{}, request, opts)
    else
      started = opts[:clock].()

      case classify(send_request(request, opts, reply_limit)) do
        {event, body} when event in [:accepted, :refused, :conflict, :rejected] ->
          advance(:confirming, event, body, request, opts)

        _ ->
          if rest != [], do: pace(opts, started)
          confirm(request, opts, rest)
      end
    end
  end

  defp pace(opts, started) do
    pause =
      min(
        max(@retry_interval - (opts[:clock].() - started), 0),
        max(remaining(opts) - @spool_budget, 0)
      )

    Keyword.get(opts, :sleep, &Process.sleep/1).(pause)
  end

  defp send_request(request, opts, reply_limit) do
    limit =
      if opts[:deadline],
        do: min(reply_limit, max(remaining(opts) - @spool_budget, 0)),
        else: reply_limit

    send =
      Keyword.get(opts, :http, fn request, limit ->
        http(request, Keyword.put(opts, :reply_limit, limit))
      end)

    timeout = if opts[:deadline], do: limit, else: :infinity
    bounded(fn -> send.(request, limit) end, timeout, {:error, :timed_out})
  end

  defp remaining(opts) do
    if opts[:deadline],
      do: max(opts[:deadline] - opts[:clock].() - @return_budget, 0),
      else: :infinity
  end

  defp bounded(fun, :infinity, _fallback), do: fun.()
  defp bounded(_fun, 0, fallback), do: fallback

  defp bounded(fun, timeout, fallback) do
    task =
      Task.async(fn ->
        Process.flag(:trap_exit, true)

        try do
          fun.()
        rescue
          _ -> fallback
        catch
          :exit, _ -> fallback
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      _ -> fallback
    end
  end

  defp result(:saved, body, %{"action" => action})
       when action in ["show", "ls", "wait", "session_explain"],
       do: body

  defp result(:saved, body, _request), do: Map.put(body, "kind", "saved")

  defp result(delivery_kind, body, request) do
    {kind, body} = Map.pop(body, :failure_kind, delivery_kind)

    message =
      case kind do
        :token_missing ->
          "FOREMAN_TOKEN_FILE is unset or unreadable; " <> queue_message(delivery_kind)

        :token_rejected ->
          "board rejected the token; stop and report; " <> queue_message(delivery_kind)

        :too_large ->
          "command is too large; send less; " <> queue_message(delivery_kind)

        :queued ->
          "foreman unavailable; event spooled for replay"

        :not_saved ->
          "foreman and spool unavailable; event not saved; agent may continue"

        :unknown ->
          "command sent; no answer received; the board may have saved it"

        :unavailable ->
          "foreman unavailable; command was not queued"

        :refused ->
          Enum.join(Enum.reject([body["warning"], body["message"]], &is_nil/1), "; ")

        :out_of_order ->
          "command out of order; current stage: #{body["stage"]}"
      end

    hint =
      case kind do
        :token_missing -> "zsh -i -c 'foreman ...'"
        kind when kind in [:queued, :unknown] -> "foreman wait #{request["request_id"]}"
        :out_of_order -> body["next_command"] || "foreman show #{request["id"]} --overlay --json"
        _ -> body["next_command"] || "foreman help"
      end

    body =
      Map.merge(body, %{
        "kind" => to_string(kind),
        "message" => message,
        "warning" => message,
        "hint" => hint
      })

    if request["action"] in ["show", "ls", "wait", "session_explain"],
      do: body,
      else: Map.put(body, "request_id", request["request_id"])
  end

  defp queue_message(:queued), do: "command queued for replay"
  defp queue_message(_), do: "command was not queued"

  defp http(request, opts) do
    url = Keyword.get(opts, :url, System.get_env("FOREMAN_URL", "http://127.0.0.1:4747"))
    uri = URI.parse(url)

    with true <-
           uri.scheme == "http" and uri.host in ["127.0.0.1", "localhost", "::1"] and
             is_nil(uri.userinfo),
         {:ok, token} <- Foreman.AgentToken.read() do
      Req.post(
        url <> "/api/commands",
        [
          json: request,
          auth: {:bearer, token},
          retry: false,
          redirect: false,
          receive_timeout: Keyword.get(opts, :reply_limit, @reply_limit),
          connect_options: [timeout: 1_000],
          pool_timeout: 1_000
        ] ++ Keyword.get(opts, :req_options, [])
      )
    else
      {:error, :token_unavailable} -> {:error, :token_unavailable}
      _ -> {:error, :not_sent}
    end
  rescue
    _ -> {:error, :timed_out}
  catch
    :exit, _ -> {:error, :timed_out}
  end

  defp spool(request, opts) do
    db = Keyword.get(opts, :database, database_options())

    case Postgrex.start_link(
           db ++
             [
               connect_timeout: 1_000,
               timeout: 1_000,
               backoff_type: :stop,
               max_restarts: 0,
               shutdown: 100
             ]
         ) do
      {:ok, pid} ->
        unless opts[:deadline], do: Process.unlink(pid)

        try do
          case Postgrex.query(
                 pid,
                 "INSERT INTO spooled_events (request_id, request) VALUES ($1, $2) ON CONFLICT (request_id) DO NOTHING",
                 [Ecto.UUID.dump!(request["request_id"]), request],
                 timeout: 1_000
               ) do
            {:ok, _} -> :ok
            _ -> :error
          end
        after
          try do
            GenServer.stop(pid, :normal, 100)
          catch
            :exit, _ -> Process.exit(pid, :kill)
          end
        end

      _ ->
        :error
    end
  rescue
    _ -> :error
  catch
    :exit, _ -> :error
  end

  defp database_options do
    url =
      Enum.find(
        [System.get_env("FOREMAN_DATABASE_URL"), System.get_env("DATABASE_URL")],
        &(is_binary(&1) and &1 != "")
      )

    case url do
      nil ->
        [
          hostname: System.get_env("PGHOST", "localhost"),
          port: String.to_integer(System.get_env("PGPORT", "5432")),
          username: System.get_env("PGUSER", "postgres"),
          password: System.get_env("PGPASSWORD", "postgres"),
          database: System.get_env("PGDATABASE", "foreman_dev")
        ]

      url ->
        uri = URI.parse(url)
        [user | password] = String.split(uri.userinfo || "postgres", ":", parts: 2)

        [
          hostname: uri.host,
          port: uri.port || 5432,
          username: URI.decode(user),
          password: URI.decode(List.first(password) || ""),
          database: URI.decode(String.trim_leading(uri.path || "", "/"))
        ]
    end
  end

  defp error(%{"error" => reason}) when is_binary(reason), do: reason
  defp error(_), do: "invalid request"
end
