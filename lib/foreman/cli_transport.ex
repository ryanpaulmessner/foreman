defmodule Foreman.CLITransport do
  @moduledoc "Bounded localhost HTTP, with a direct Postgres fallback. No local data files."

  def deliver(request, opts \\ []) do
    {event, body} = classify(http(request, opts))

    {event, body} =
      if event in [:not_sent, :timed_out] and
           (request["transient"] == true or request["action"] in ["show", "ls", "wait"]),
         do: {:not_queued, %{}},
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

  defp classify({:error, :not_sent}), do: {:not_sent, %{}}

  defp classify({:error, %Req.TransportError{reason: reason}})
       when reason in [:econnrefused, :nxdomain, :enetunreach, :ehostunreach],
       do: {:not_sent, %{}}

  # A timeout or closed connection does not prove that no bytes were sent.
  defp classify(_), do: {:timed_out, %{}}

  defp advance(state, event, body, request, opts) do
    {next, [effect]} = Foreman.DeliveryMachine.step(state, event, %{})

    case effect do
      {:reply, kind} ->
        {if(kind == :out_of_order, do: 3, else: 0), result(kind, body, request)}

      {:persist, :request} ->
        persist = Keyword.get(opts, :spool, &spool(&1, opts))
        result = if persist.(request) == :ok, do: :saved, else: :failed
        advance(next, result, %{}, request, opts)
    end
  end

  defp result(:saved, body, %{"action" => action}) when action in ["show", "ls", "wait"],
    do: body

  defp result(:saved, body, _request), do: Map.put(body, "kind", "saved")

  defp result(kind, body, request) do
    message =
      case kind do
        :queued -> "foreman unavailable; event spooled for replay"
        :not_saved -> "foreman and spool unavailable; event not saved; agent may continue"
        :unknown -> "command sent; no answer received; the board may have saved it"
        :unavailable -> "foreman unavailable; command was not queued"
        :refused -> Enum.join(Enum.reject([body["warning"], body["message"]], &is_nil/1), "; ")
        :out_of_order -> "command out of order; current stage: #{body["stage"]}"
      end

    hint =
      case kind do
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

    if request["action"] in ["show", "ls", "wait"],
      do: body,
      else: Map.put(body, "request_id", request["request_id"])
  end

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
          receive_timeout: 2_000,
          connect_options: [timeout: 1_000],
          pool_timeout: 1_000
        ] ++ Keyword.get(opts, :req_options, [])
      )
    else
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
        Process.unlink(pid)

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
