defmodule Foreman.CLIConfirmationTest do
  use ExUnit.Case, async: true
  alias Foreman.CLITransport

  for ready_at <- [5_000, 20_000] do
    test "a receipt ready after #{ready_at} ms saves the same ask" do
      clock = :atomics.new(1, [])
      board = start_supervised!({Agent, fn -> %{requests: [], cards: %{}, executions: 0} end})
      request = request()

      http = fn value, limit ->
        Agent.update(board, fn state ->
          %{
            requests: [value | state.requests],
            cards: Map.put_new(state.cards, value["request_id"], value),
            executions:
              state.executions +
                if(Map.has_key?(state.cards, value["request_id"]), do: 0, else: 1)
          }
        end)

        now = :atomics.get(clock, 1)
        :atomics.add(clock, 1, min(limit, max(unquote(ready_at) - now, 0)))

        if :atomics.get(clock, 1) >= unquote(ready_at),
          do: {:ok, %{status: 200, body: %{"request_id" => value["request_id"]}}},
          else: {:error, %Req.TransportError{reason: :timeout}}
      end

      assert {0, %{"kind" => "saved", "request_id" => id}} =
               CLITransport.deliver(request, options(clock, http, fn _ -> flunk("spooled") end))

      assert id == request["request_id"]
      assert :atomics.get(clock, 1) == unquote(ready_at)
      assert %{cards: cards, requests: requests, executions: 1} = Agent.get(board, & &1)
      assert map_size(cards) == 1
      assert length(requests) == if(unquote(ready_at) == 5_000, do: 2, else: 4)
      assert Enum.uniq(requests) == [request]
    end
  end

  for spool_result <- [:ok, :error] do
    test "never answering ends unknown inside forty seconds with spool #{spool_result}" do
      clock = :atomics.new(1, [])
      board = start_supervised!({Agent, fn -> [] end})
      request = request()
      parent = self()

      http = fn value, limit ->
        Agent.update(board, &[{value, limit} | &1])
        :atomics.add(clock, 1, limit)
        {:error, %Req.TransportError{reason: :timeout}}
      end

      spool = fn value ->
        send(parent, {:spooled, value})
        :atomics.add(clock, 1, 1_000)
        unquote(spool_result)
      end

      assert {0, body} = CLITransport.deliver(request, options(clock, http, spool))
      assert body["kind"] == "unknown"
      assert body["request_id"] == request["request_id"]
      assert body["hint"] == "foreman wait #{request["request_id"]}"
      assert body["warning"] == body["message"]
      assert_receive {:spooled, ^request}
      assert :atomics.get(clock, 1) in 38_000..40_000
      sends = Agent.get(board, &Enum.reverse/1)
      assert length(sends) == 5
      assert Enum.map(sends, &elem(&1, 1)) == [2_000, 4_000, 8_000, 16_000, 8_450]
      assert Enum.uniq(Enum.map(sends, &elem(&1, 0))) == [request]
    end
  end

  for {status, response, kind, code} <- [
        {200, %{"request_id" => "stored-id"}, "saved", 0},
        {409, %{"stage" => "queued", "allowed" => ["dispatch"]}, "out_of_order", 3},
        {422, %{"error" => "try_it_missing", "missing" => ["try_it"]}, "refused", 0},
        {404, %{"error" => "not_found"}, "refused", 0}
      ] do
    test "second send returns HTTP #{status} to the caller" do
      clock = :atomics.new(1, [])

      http = fn _, _ ->
        if :atomics.get(clock, 1) == 0 do
          :atomics.add(clock, 1, 2_000)
          {:error, %Req.TransportError{reason: :timeout}}
        else
          {:ok, %{status: unquote(status), body: unquote(Macro.escape(response))}}
        end
      end

      assert {unquote(code), body} =
               CLITransport.deliver(
                 request(),
                 options(clock, http, fn _ -> flunk("spooled answer") end)
               )

      assert body["kind"] == unquote(kind)
      for {key, value} <- unquote(Macro.escape(response)), do: assert(body[key] == value)
    end
  end

  test "a connection failure during confirmation cannot erase the earlier send" do
    clock = :atomics.new(1, [])

    http = fn _, _ ->
      if :atomics.get(clock, 1) == 0 do
        :atomics.add(clock, 1, 2_000)
        {:error, %Req.TransportError{reason: :timeout}}
      else
        {:error, %Req.TransportError{reason: :econnrefused}}
      end
    end

    assert {0, %{"kind" => "unknown"}} =
             CLITransport.deliver(request(), options(clock, http, fn _ -> :error end))

    assert :atomics.get(clock, 1) <= 40_000
  end

  for failure <- [:unavailable, :connection_refused] do
    test "immediate #{failure} counts toward five sends without waiting out the budget" do
      clock = :atomics.new(1, [])
      board = start_supervised!({Agent, fn -> [] end})

      http = fn _, _ ->
        now = :atomics.get(clock, 1)
        Agent.update(board, &[now | &1])

        if unquote(failure) == :unavailable do
          {:ok, %{status: 503, body: %{}}}
        else
          reason = if now == 0, do: :timeout, else: :econnrefused
          {:error, %Req.TransportError{reason: reason}}
        end
      end

      assert {0, %{"kind" => "unknown"}} =
               CLITransport.deliver(request(), options(clock, http, fn _ -> :ok end))

      assert Agent.get(board, &Enum.reverse/1) == [0, 100, 200, 300, 400]
      assert :atomics.get(clock, 1) == 400
    end
  end

  for attributes <- [
        %{"action" => "event", "kind" => "ticket", "event" => "progress"},
        %{"action" => "attach"},
        %{"action" => "detach"},
        %{"action" => "ask", "request_kind" => "session_waiting", "transient" => true},
        %{"action" => "session_register", "transient" => true},
        %{"action" => "show"},
        %{"action" => "ls"},
        %{"action" => "wait"}
      ] do
    test "#{inspect(attributes)} is never resent" do
      clock = :atomics.new(1, [])
      request = Map.merge(request(), unquote(Macro.escape(attributes)))
      parent = self()

      http = fn value, limit ->
        send(parent, {:sent, value})
        :atomics.add(clock, 1, limit)
        {:error, %Req.TransportError{reason: :timeout}}
      end

      assert {0, body} = CLITransport.deliver(request, options(clock, http, fn _ -> :ok end))
      assert body["kind"] in ["unknown", "unavailable"]
      assert_receive {:sent, ^request}
      refute_received {:sent, _}
      assert :atomics.get(clock, 1) == 2_000
    end
  end

  for attributes <- [
        %{"action" => "ask_update"},
        %{"action" => "withdraw"},
        %{"action" => "card_reply"},
        %{"action" => "answer"},
        %{"action" => "event", "kind" => "epic"}
      ] do
    test "#{inspect(attributes)} confirms with the unchanged envelope" do
      clock = :atomics.new(1, [])
      request = Map.merge(request(), unquote(Macro.escape(attributes)))

      http = fn ^request, _ ->
        if :atomics.get(clock, 1) == 0 do
          :atomics.add(clock, 1, 2_000)
          {:error, %Req.TransportError{reason: :timeout}}
        else
          {:ok, %{status: 200, body: %{}}}
        end
      end

      assert {0, %{"kind" => "saved"}} =
               CLITransport.deliver(request, options(clock, http, fn _ -> flunk("spooled") end))
    end
  end

  test "blocked HTTP and spool workers are stopped before the total deadline" do
    calls = :atomics.new(1, [])
    started = System.monotonic_time(:millisecond)
    parent = self()

    clock = fn ->
      if :atomics.add_get(calls, 1, 1) == 1,
        do: started,
        else: System.monotonic_time(:millisecond) + 38_000
    end

    block = fn name ->
      send(parent, {name, self()})

      receive do
        :never -> :ok
      end
    end

    assert {0, %{"kind" => "unknown"}} =
             CLITransport.deliver(request(),
               clock: clock,
               http: fn _, _ -> block.(:http) end,
               spool: fn _ -> block.(:spool) end
             )

    assert System.monotonic_time(:millisecond) - started < 2_000

    for name <- [:http, :spool] do
      assert_received {^name, pid}
      monitor = Process.monitor(pid)
      assert_receive {:DOWN, ^monitor, :process, ^pid, _}
    end
  end

  test "a spool exit after a timeout still returns unknown" do
    clock = :atomics.new(1, [])

    http = fn _, limit ->
      :atomics.add(clock, 1, limit)
      {:error, %Req.TransportError{reason: :timeout}}
    end

    assert {0, %{"kind" => "unknown"}} =
             CLITransport.deliver(request(), options(clock, http, fn _ -> exit(:spool_down) end))
  end

  defp request do
    %{"action" => "ask", "request_kind" => "decision", "request_id" => Ecto.UUID.generate()}
  end

  defp options(clock, http, spool) do
    [
      url: "http://127.0.0.1:1",
      clock: fn -> :atomics.get(clock, 1) end,
      sleep: fn milliseconds -> :atomics.add(clock, 1, milliseconds) end,
      http: http,
      spool: spool
    ]
  end
end
