defmodule Foreman.CLITransportTest do
  use Foreman.DataCase, async: false
  import ExUnit.CaptureIO
  alias Foreman.{CLI, Repo, Overlay}

  setup_all do
    Mix.Task.run("escript.build", ["--no-compile"])
    :ok
  end

  setup do
    path = Path.join(System.tmp_dir!(), "cli-token-#{System.unique_integer([:positive])}")
    File.write!(path, "test-only-token-long")
    old = Application.get_env(:foreman, :token_file)
    Application.put_env(:foreman, :token_file, path)

    on_exit(fn ->
      File.rm!(path)

      if old,
        do: Application.put_env(:foreman, :token_file, old),
        else: Application.delete_env(:foreman, :token_file)
    end)

    %{token: path}
  end

  test "built escript reports unknown when a board receives the write but never replies", %{
    token: token
  } do
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, {_, port}} = :inet.sockname(listener)
    on_exit(fn -> :gen_tcp.close(listener) end)
    parent = self()

    start_supervised!(
      {Task,
       fn ->
         {:ok, socket} = :gen_tcp.accept(listener)
         {:ok, bytes} = :gen_tcp.recv(socket, 0, 5_000)
         send(parent, {:received, bytes})

         receive do
           :close -> :gen_tcp.close(socket)
         end
       end}
    )

    {output, status} =
      System.cmd(Path.expand("foreman"), ["progress", "s-1", "working", "--json"],
        env: [
          {"FOREMAN_URL", "http://127.0.0.1:#{port}"},
          {"FOREMAN_TOKEN_FILE", token},
          {"PGHOST", "127.0.0.1"},
          {"PGPORT", "1"},
          {"FOREMAN_DATABASE_URL", nil},
          {"DATABASE_URL", nil}
        ],
        stderr_to_stdout: true
      )

    assert status == 0
    assert_receive {:received, "POST /api/commands " <> _}
    body = Jason.decode!(output)
    assert body["kind"] == "unknown"
    assert body["hint"] == "foreman wait #{body["request_id"]}"
    assert body["warning"] == body["message"]
    refute body["message"] =~ "not saved"
  end

  test "built CLI returns saved, refused, and pending timeout codes", %{token: token} do
    for {args, status, response, expected} <- [
          {["ask", "decision", "s-1"], 200, %{"id" => "card-id", "state" => "pending"}, 0},
          {["ask", "decision", "s-1"], 422, %{"error" => "try_it_missing"}, 4},
          {["wait", "card-id", "--timeout", "0"], 200, %{"id" => "card-id", "state" => "pending"},
           9}
        ] do
      {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
      {:ok, {_, port}} = :inet.sockname(listener)
      on_exit(fn -> :gen_tcp.close(listener) end)

      worker =
        start_supervised!(
          {Task,
           fn ->
             {:ok, socket} = :gen_tcp.accept(listener)
             {:ok, _} = :gen_tcp.recv(socket, 0, 5_000)
             body = Jason.encode!(response)

             :ok =
               :gen_tcp.send(
                 socket,
                 "HTTP/1.1 #{status} Result\r\ncontent-type: application/json\r\ncontent-length: #{byte_size(body)}\r\nconnection: close\r\n\r\n#{body}"
               )

             :gen_tcp.close(socket)
           end},
          id: port
        )

      ref = Process.monitor(worker)

      {output, code} =
        System.cmd(Path.expand("foreman"), args ++ ["--json"],
          env: [
            {"FOREMAN_URL", "http://127.0.0.1:#{port}"},
            {"FOREMAN_TOKEN_FILE", token},
            {"PGPORT", "1"},
            {"FOREMAN_DATABASE_URL", nil},
            {"DATABASE_URL", nil}
          ],
          stderr_to_stdout: true
        )

      assert code == expected
      body = Jason.decode!(output)

      if status == 422 do
        assert body["kind"] == "refused"
        assert {:ok, _} = Ecto.UUID.cast(body["request_id"])
      else
        assert body["id"] == "card-id"
        assert body["state"] == "pending"
      end

      assert_receive {:DOWN, ^ref, :process, ^worker, :normal}
    end
  end

  test "empty environment reports token_missing with a listening scratch board" do
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, {_, port}} = :inet.sockname(listener)
    on_exit(fn -> :gen_tcp.close(listener) end)

    {output, 0} =
      System.cmd(
        "env",
        [
          "-i",
          "HOME=#{System.user_home!()}",
          "PATH=#{System.get_env("PATH")}",
          "FOREMAN_URL=http://127.0.0.1:#{port}",
          Path.expand("foreman"),
          "show",
          "s-1",
          "--overlay",
          "--json"
        ],
        stderr_to_stdout: true
      )

    assert %{"kind" => "token_missing", "message" => message, "hint" => "zsh -i -c 'foreman ...'"} =
             Jason.decode!(output)

    assert message == "FOREMAN_TOKEN_FILE is unset or unreadable; command was not queued"
    assert {:error, :timeout} = :gen_tcp.accept(listener, 0)
  end

  test "FOREMAN_SESSION reaches the registered pane build through the API" do
    old = System.get_env("FOREMAN_SESSION")
    System.put_env("FOREMAN_SESSION", "report-pane-build")

    on_exit(fn ->
      if old,
        do: System.put_env("FOREMAN_SESSION", old),
        else: System.delete_env("FOREMAN_SESSION")
    end)

    {200, %{id: id}} =
      Foreman.AgentCommands.execute(%{
        "action" => "session_register",
        "name" => "report-pane-build",
        "pane" => "%22",
        "workdir" => "/tmp/build",
        "harness" => "pi"
      })

    Req.Test.stub(__MODULE__, fn conn -> ForemanWeb.Endpoint.call(conn, []) end)

    output =
      capture_io(fn ->
        assert CLI.run(~w(session report --state idle --seq 1 --json),
                 url: "http://127.0.0.1:1",
                 req_options: [plug: {Req.Test, __MODULE__}]
               ) == 0
      end)

    assert %{"id" => ^id, "state" => "idle"} = Jason.decode!(output)
    assert Foreman.AgentSessions.get(id).report_seq == 1
  end

  test "an unavailable session report returns fast without a spool write" do
    Req.Test.stub(__MODULE__, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)
    before = Repo.aggregate("spooled_events", :count)
    started = System.monotonic_time(:millisecond)

    output =
      capture_io(fn ->
        assert CLI.run(~w(session report --state idle --seq 1 --session pane-build --json),
                 url: "http://127.0.0.1:1",
                 req_options: [plug: {Req.Test, __MODULE__}],
                 database: Repo.config()
               ) == 0
      end)

    body = Jason.decode!(output)
    assert body["kind"] == "unavailable"
    assert body["message"] == "foreman unavailable; command was not queued"
    assert body["warning"] == body["message"]
    assert body["hint"] == "foreman help"
    assert System.monotonic_time(:millisecond) - started < 3_000
    assert Repo.aggregate("spooled_events", :count) == before
  end

  test "every CLI write verb reaches the API, including drafts and cross-repo links" do
    # Run outside any checkout: this repo now has tickets/, which would route ticket verbs to files.
    outside = Path.join(System.tmp_dir!(), "cli-outside-#{System.unique_integer([:positive])}")
    File.mkdir_p!(outside)
    on_exit(fn -> File.rm_rf(outside) end)

    {:ok, config} =
      Foreman.Config.parse_layers([{"defaults", File.read!("priv/foreman.defaults.toml")}])

    config =
      Map.put(config, "repos", [
        %{"key" => "sample", "path" => "/tmp/sample", "enabled" => true},
        %{"key" => "other", "path" => "/tmp/other", "enabled" => true}
      ])

    Repo.insert_all("board_config", [
      %{id: 1, config: config, source: "test", discovered: [], loaded_at: DateTime.utc_now()}
    ])

    Foreman.Beads.Projection.replace(
      "sample",
      Enum.map_join(
        [
          %{id: "s-1", title: "Ticket", issue_type: "task", status: "open"},
          %{id: "s-e", title: "Epic", issue_type: "epic", status: "open"}
        ],
        "\n",
        &Jason.encode!/1
      )
    )

    Foreman.Beads.Projection.replace(
      "other",
      Jason.encode!(%{id: "o-e", title: "Other epic", issue_type: "epic", status: "open"})
    )

    Req.Test.stub(__MODULE__, fn conn -> ForemanWeb.Endpoint.call(conn, []) end)

    for {args, stage} <- [
          {["dispatch", "s-1", "--session", "build"], "dispatched"},
          {["progress", "s-1", "working"], "building"},
          {["report", "s-1", "--path", "report.md"], "reported"},
          {["review", "s-1"], "in_review"},
          {["changes", "s-1", "fix it"], "building"},
          {["report", "s-1"], "reported"},
          {["review", "s-1"], "in_review"},
          {["commit", "s-1", "--sha", "abc"], "committed"},
          {["abandon", "s-1"], "abandoned"},
          {["revive", "s-1"], "queued"},
          {["epic", "create", "idea", "--title", "Idea", "--project", "sample"], "idea"},
          {["epic", "spec", "idea", "--project", "sample"], "speccing"},
          {["epic", "approve", "idea", "--spec", "spec.md", "--project", "sample"],
           "spec_approved"},
          {["epic", "abandon", "idea", "--project", "sample"], "abandoned"},
          {["epic", "revive", "idea", "--project", "sample"], "idea"},
          {["epic", "spec", "idea", "--project", "sample"], "speccing"},
          {["epic", "approve", "idea", "--project", "sample"], "spec_approved"},
          {["epic", "ticket", "idea", "--beads-epic-id", "s-e", "--project", "sample"],
           "ticketed"},
          {["attach", "s-1", "--epic", "o-e"], "queued"},
          {["detach", "s-1", "--epic", "o-e"], "queued"},
          {["show", "s-1"], "queued"}
        ] do
      output =
        capture_io(fn ->
          assert CLI.run(args ++ ["--json"],
                   req_options: [plug: {Req.Test, __MODULE__}],
                   cwd: outside
                 ) == 0
        end)

      assert Jason.decode!(output)["stage"] == stage, inspect(args) <> ": " <> output
    end

    output =
      capture_io(fn ->
        assert CLI.run(["ls", "--stage", "queued", "--json"],
                 req_options: [plug: {Req.Test, __MODULE__}]
               ) == 0
      end)

    assert Jason.decode!(output)["items"] == [
             %{"repo" => "sample", "id" => "s-1", "stage" => "queued"}
           ]
  end

  test "JSON mode also covers malformed CLI input" do
    output = capture_io(fn -> assert CLI.run(["review", "s-1", "--typo", "--json"]) == 0 end)
    assert Jason.decode!(output)["warning"] =~ "usage"
  end

  test "JSON output and exit 3 preserve the API's stage and allowed events" do
    Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])

    Foreman.Beads.Projection.replace(
      "sample",
      Jason.encode!(%{id: "s-1", title: "Test", status: "open", issue_type: "task"})
    )

    Req.Test.stub(__MODULE__, fn conn -> ForemanWeb.Endpoint.call(conn, []) end)
    # Explicit project avoids requiring a global config fixture for this HTTP contract.
    request = %{
      "repo" => "sample",
      "id" => "s-1",
      "action" => "event",
      "event" => "review",
      "request_id" => Ecto.UUID.generate()
    }

    assert {3, %{"stage" => "queued", "allowed" => allowed}} =
             Foreman.CLITransport.deliver(request, req_options: [plug: {Req.Test, __MODULE__}])

    assert "dispatch" in allowed

    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(conn |> Plug.Conn.put_status(409), %{
        stage: "queued",
        allowed: ["dispatch", "abandon"]
      })
    end)

    output =
      capture_io(fn ->
        assert CLI.run(["review", "s-1", "--json"], req_options: [plug: {Req.Test, __MODULE__}]) ==
                 3
      end)

    assert %{"stage" => "queued", "allowed" => ["dispatch", "abandon"], "kind" => "out_of_order"} =
             Jason.decode!(output)
  end

  test "app unavailable writes directly to Postgres and still exits zero" do
    id = isolated_spool_id()

    request = %{
      "request_id" => Ecto.UUID.generate(),
      "action" => "event",
      "event" => "progress",
      "id" => id
    }

    db = Keyword.take(Repo.config(), [:hostname, :port, :username, :password, :database])

    assert {0, %{"warning" => "foreman unavailable; event spooled for replay"}} =
             Foreman.CLITransport.deliver(request, url: "http://127.0.0.1:1", database: db)

    Ecto.Adapters.SQL.Sandbox.unboxed_run(Repo, fn ->
      uuid = Ecto.UUID.dump!(request["request_id"])

      assert Repo.one(from s in "spooled_events", where: s.request_id == ^uuid, select: s.request) ==
               request
    end)
  end

  test "built escript uses PG settings when database URL variables are empty" do
    id = isolated_spool_id()

    {output, status} =
      System.cmd(Path.expand("foreman"), ["progress", id, "offline", "--json"],
        env: [
          {"FOREMAN_URL", "http://127.0.0.1:1"},
          {"FOREMAN_TOKEN_FILE", "/does-not-exist"},
          {"PGHOST", "127.0.0.1"},
          {"PGPORT", "5432"},
          {"PGUSER", "postgres"},
          {"PGPASSWORD", "postgres"},
          {"PGDATABASE", Repo.config()[:database]},
          {"FOREMAN_DATABASE_URL", ""},
          {"DATABASE_URL", ""}
        ],
        stderr_to_stdout: true
      )

    assert status == 0
    body = Jason.decode!(output)
    assert body["kind"] == "token_missing"

    assert body["warning"] ==
             "FOREMAN_TOKEN_FILE is unset or unreadable; command queued for replay"

    uuid = Ecto.UUID.dump!(body["request_id"])

    Ecto.Adapters.SQL.Sandbox.unboxed_run(Repo, fn ->
      assert Repo.one(from s in "spooled_events", where: s.request_id == ^uuid, select: s.state) ==
               "pending"
    end)
  end

  defp isolated_spool_id do
    id = "cli-spool-#{Ecto.UUID.generate()}"

    on_exit(fn ->
      Ecto.Adapters.SQL.Sandbox.unboxed_run(Repo, fn ->
        Repo.delete_all(from s in "spooled_events", where: fragment("?->>'id'", s.request) == ^id)
      end)
    end)

    id
  end

  test "built escript survives a failed linked Postgres connection", %{token: token} do
    {output, status} =
      System.cmd(Path.expand("foreman"), ["progress", "s-1", "offline", "--json"],
        env: [
          {"FOREMAN_URL", "http://127.0.0.1:1"},
          {"FOREMAN_TOKEN_FILE", token},
          {"PGHOST", "127.0.0.1"},
          {"PGPORT", "1"},
          {"FOREMAN_DATABASE_URL", nil},
          {"DATABASE_URL", nil}
        ],
        stderr_to_stdout: true
      )

    assert status == 0
    assert Jason.decode!(output)["warning"] =~ "event not saved"
  end

  @tag capture_log: true
  test "Postgres unavailable too is a warning, exit zero, bounded wait" do
    output =
      capture_io(fn ->
        assert CLI.run(["progress", "s-1", "working", "--json"],
                 url: "http://127.0.0.1:1",
                 database: [hostname: "127.0.0.1", port: 1, username: "none", database: "none"]
               ) == 0
      end)

    assert Jason.decode!(output)["warning"] =~ "event not saved"
  end

  @tag capture_log: true
  test "missing token spools without making an HTTP request" do
    Application.put_env(:foreman, :token_file, "/does-not-exist")

    output =
      capture_io(fn ->
        assert CLI.run(["review", "s-1", "--json"],
                 database: [hostname: "127.0.0.1", port: 1, username: "none", database: "none"]
               ) == 0
      end)

    assert Jason.decode!(output)["kind"] == "token_missing"

    assert Jason.decode!(output)["warning"] ==
             "FOREMAN_TOKEN_FILE is unset or unreadable; command was not queued"
  end

  test "a session_waiting ask is never spooled when foreman is unavailable" do
    outside = Path.join(System.tmp_dir!(), "cli-outside-#{System.unique_integer([:positive])}")
    File.mkdir_p!(outside)
    on_exit(fn -> File.rm_rf(outside) end)
    db = Keyword.take(Repo.config(), [:hostname, :port, :username, :password, :database])
    ticket = isolated_spool_id()

    count = fn ->
      Ecto.Adapters.SQL.Sandbox.unboxed_run(Repo, fn ->
        Repo.one(
          from s in "spooled_events",
            where: fragment("?->>'id' = ?", s.request, ^ticket),
            select: count()
        )
      end)
    end

    capture_io(fn ->
      assert CLI.run(
               [
                 "ask",
                 "session_waiting",
                 ticket,
                 "--reason",
                 "input",
                 "--session",
                 "s-1",
                 "--json"
               ],
               url: "http://127.0.0.1:1",
               database: db,
               cwd: outside
             ) == 0
    end)

    assert count.() == 0
  end
end
