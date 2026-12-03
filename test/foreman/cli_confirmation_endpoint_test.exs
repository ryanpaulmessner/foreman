defmodule Foreman.CLIConfirmationEndpointTest do
  use Foreman.DataCase, async: false
  import ExUnit.CaptureIO
  alias Foreman.{CLI, CLITransport, Overlay, Repo, Requests}

  setup do
    Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])

    {:ok, config} =
      Foreman.Config.parse_layers([{"defaults", File.read!("priv/foreman.defaults.toml")}])

    config =
      Map.put(config, "repos", [%{"key" => "sample", "path" => "/tmp/sample", "enabled" => true}])

    Repo.insert_all("board_config", [
      %{id: 1, config: config, source: "test", discovered: [], loaded_at: DateTime.utc_now()}
    ])

    path = Path.join(System.tmp_dir!(), "confirmation-token-#{Ecto.UUID.generate()}")
    File.write!(path, "test-only-token-long")
    old = Application.get_env(:foreman, :token_file)
    Application.put_env(:foreman, :token_file, path)

    on_exit(fn ->
      File.rm!(path)
      Application.put_env(:foreman, :token_file, old)
    end)

    Req.Test.stub(__MODULE__, &ForemanWeb.Endpoint.call(&1, []))
    :ok
  end

  test "the HTTP client receives the growing reply limits" do
    clock = :atomics.new(1, [])
    parent = self()

    adapter = fn request ->
      limit = request.options.receive_timeout
      send(parent, {:reply_limit, limit})
      :atomics.add(clock, 1, limit)
      {request, %Req.TransportError{reason: :timeout}}
    end

    assert {0, %{"kind" => "unknown"}} =
             CLITransport.deliver(request(),
               url: "http://127.0.0.1:1",
               clock: fn -> :atomics.get(clock, 1) end,
               sleep: fn ms -> :atomics.add(clock, 1, ms) end,
               req_options: [adapter: adapter],
               spool: fn _ -> :ok end
             )

    for expected <- [2_000, 4_000, 8_000, 16_000, 8_450] do
      assert_received {:reply_limit, ^expected}
    end

    refute_received {:reply_limit, _}
  end

  test "CLI prints one card id after losing the first endpoint response; spool replay returns its receipt" do
    clock = :atomics.new(1, [])
    parent = self()

    Req.Test.stub(__MODULE__, fn conn ->
      response = ForemanWeb.Endpoint.call(conn, [])
      send(parent, {:answer, Jason.decode!(response.resp_body)})

      if :atomics.get(clock, 1) == 0 do
        :atomics.add(clock, 1, 2_000)
        Req.Test.transport_error(conn, :timeout)
      else
        response
      end
    end)

    output =
      capture_io(fn ->
        assert CLI.run(
                 [
                   "ask",
                   "decision",
                   "s-1",
                   "--project",
                   "sample",
                   "--question",
                   "Which?",
                   "--text",
                   "What: Check\nPart of: Test\nWhy now: Verify"
                 ],
                 options() ++ [clock: fn -> :atomics.get(clock, 1) end]
               ) == 0
      end)

    id = String.trim(output)
    assert {:ok, _} = Ecto.UUID.cast(id)
    assert_receive {:answer, first}
    assert_receive {:answer, ^first}
    assert first["id"] == id
    assert Requests.get(id).state == "pending"
    assert Repo.aggregate("approval_requests", :count) == 1
    assert Repo.aggregate("agent_receipts", :count) == 1
    %{rows: [[envelope]]} = Repo.query!("SELECT request FROM agent_receipts")
    assert :ok = Foreman.Spool.enqueue(envelope)
    assert :ok = Foreman.Spool.replay()
    assert Repo.aggregate("approval_requests", :count) == 1
  end

  for {status, changes} <- [
        {200, %{}},
        {409, %{"action" => "event", "event" => "commit", "kind" => "ticket"}},
        {422, %{"facts" => %{}}}
      ] do
    test "HTTP #{status} repeats the exact stored result" do
      request = Map.merge(request(), unquote(Macro.escape(changes)))
      first = post(request)
      assert first.status == unquote(status)
      assert Repo.aggregate("agent_receipts", :count) == 1
      assert post(request) == first
      assert Repo.aggregate("agent_receipts", :count) == 1
    end
  end

  test "404 stores no receipt and a repeat can find the newly available card" do
    card_id = Ecto.UUID.generate()

    request = %{
      "action" => "withdraw",
      "id" => card_id,
      "actor" => "pi",
      "session" => "build",
      "reason" => "Finished",
      "request_id" => Ecto.UUID.generate()
    }

    assert %{status: 404} = post(request)
    assert Repo.aggregate("agent_receipts", :count) == 0

    assert {:ok, _} =
             Requests.ask({"sample", "s-1"}, "decision", %{
               "request_id" => card_id,
               "actor" => "pi",
               "session" => "build",
               "facts" => Foreman.DecisionFacts.valid(%{"question" => "Which?"})
             })

    assert %{status: 200, body: %{"state" => "withdrawn"}} = post(request)
    assert Repo.aggregate("agent_receipts", :count) == 1
  end

  test "a 503 before the endpoint has no receipt and confirmation runs the request" do
    clock = :atomics.new(1, [])

    Req.Test.stub(__MODULE__, fn conn ->
      if :atomics.get(clock, 1) == 0 do
        :atomics.add(clock, 1, 100)
        Plug.Conn.send_resp(conn, 503, "unavailable")
      else
        ForemanWeb.Endpoint.call(conn, [])
      end
    end)

    assert {0, %{"kind" => "saved"}} =
             CLITransport.deliver(
               request(),
               options() ++ [clock: fn -> :atomics.get(clock, 1) end]
             )

    assert Repo.aggregate("agent_receipts", :count) == 1
    assert Repo.aggregate("approval_requests", :count) == 1
  end

  test "review_ui with a six MB video saves one card through a slow scratch HTTP board under load" do
    root = Foreman.ScratchDocs.dir("confirm-video")
    File.mkdir_p!(root)
    on_exit(fn -> File.rm_rf!(root) end)
    video = Path.join(root, "review.webm")

    case System.get_env("FOREMAN_TEST_VIDEO") do
      nil -> File.write!(video, <<0x1A, 0x45, 0xDF, 0xA3>> <> :binary.copy(<<0>>, 6_000_000 - 4))
      source -> File.cp!(source, video)
    end

    assert File.stat!(video).size >= 6_000_000

    load = fn loop ->
      receive do
        :stop -> :ok
      after
        0 ->
          :crypto.hash(:sha256, :binary.copy(<<1>>, 16_384))
          loop.(loop)
      end
    end

    workers =
      for n <- 1..4 do
        start_supervised!(Supervisor.child_spec({Task, fn -> load.(load) end}, id: {:load, n}))
      end

    calls = :atomics.new(1, [])
    parent = self()

    plug = fn conn, _ ->
      conn =
        Plug.Conn.register_before_send(conn, fn response ->
          if :atomics.add_get(calls, 1, 1) == 1 do
            send(parent, {:delayed_response, self()})

            receive do
              :release -> :ok
            after
              10_000 -> :ok
            end
          end

          response
        end)

      ForemanWeb.Endpoint.call(conn, [])
    end

    server =
      start_supervised!({Bandit, plug: plug, port: 0, ip: {127, 0, 0, 1}, startup_log: false})

    {:ok, {_, port}} = ThousandIsland.listener_info(server)
    started = System.monotonic_time(:millisecond)

    output =
      capture_io(fn ->
        assert CLI.run(
                 [
                   "ask",
                   "review_ui",
                   "s-1",
                   "--project",
                   "sample",
                   "--question",
                   "Review?",
                   "--artifact",
                   "https://example.com/review",
                   "--video",
                   video,
                   "--scratchpad",
                   root,
                   "--json"
                 ],
                 url: "http://127.0.0.1:#{port}",
                 spool: fn _ -> flunk("scratch board spooled") end
               ) == 0
      end)

    assert System.monotonic_time(:millisecond) - started < 40_000
    body = Jason.decode!(output)
    assert body["kind"] == "saved"
    assert Requests.get(body["id"]).facts["video"] == video
    assert Repo.aggregate("approval_requests", :count) == 1
    assert Repo.aggregate("agent_receipts", :count) == 1
    assert_receive {:delayed_response, first_handler}
    send(first_handler, :release)

    for pid <- workers do
      ref = Process.monitor(pid)
      send(pid, :stop)
      assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
    end
  end

  defp request do
    %{
      "action" => "ask",
      "repo" => "sample",
      "id" => "s-1",
      "request_kind" => "decision",
      "facts" => Foreman.DecisionFacts.valid(%{"question" => "Which?"}),
      "request_id" => Ecto.UUID.generate()
    }
  end

  defp post(request) do
    {:ok, response} =
      Req.post("http://127.0.0.1/api/commands",
        json: request,
        auth: {:bearer, "test-only-token-long"},
        plug: {Req.Test, __MODULE__},
        retry: false
      )

    %{status: response.status, body: response.body}
  end

  defp options,
    do: [req_options: [plug: {Req.Test, __MODULE__}], spool: fn _ -> flunk("spooled") end]
end
