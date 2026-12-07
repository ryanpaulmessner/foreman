defmodule Foreman.CLIResultsTest do
  use ExUnit.Case, async: false
  import ExUnit.CaptureIO
  alias Foreman.{CLI, CLITransport}

  setup do
    path = Path.join(System.tmp_dir!(), "results-token-#{Ecto.UUID.generate()}")
    File.write!(path, "test-only-token-long")
    old = Application.get_env(:foreman, :token_file)
    Application.put_env(:foreman, :token_file, path)

    on_exit(fn ->
      File.rm!(path)

      if old,
        do: Application.put_env(:foreman, :token_file, old),
        else: Application.delete_env(:foreman, :token_file)
    end)

    :ok
  end

  test "board down and spool up queues the original request" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :econnrefused))
    request = request()
    parent = self()

    assert {0, body} =
             CLITransport.deliver(
               request,
               options(fn value ->
                 send(parent, {:spooled, value})
                 :ok
               end)
             )

    assert body["kind"] == "queued"
    assert body["request_id"] == request["request_id"]
    assert_receive {:spooled, ^request}
  end

  test "missing token never sends and queues the original request" do
    Application.put_env(:foreman, :token_file, "/does-not-exist")
    Req.Test.stub(__MODULE__, fn _ -> flunk("missing token sent HTTP") end)
    request = request()

    parent = self()

    assert {0, body} =
             CLITransport.deliver(
               request,
               options(fn value ->
                 send(parent, {:spooled, value})
                 :ok
               end)
             )

    assert body["kind"] == "token_missing"

    assert body["message"] ==
             "FOREMAN_TOKEN_FILE is unset or unreadable; command queued for replay"

    assert body["hint"] == "zsh -i -c 'foreman ...'"
    assert_receive {:spooled, ^request}
  end

  test "401 is final and queues the original request" do
    parent = self()

    Req.Test.stub(__MODULE__, fn conn ->
      send(parent, :sent)
      Req.Test.json(Plug.Conn.put_status(conn, 401), %{"message" => "ignored"})
    end)

    request = request()

    assert {0, body} =
             CLITransport.deliver(
               request,
               options(fn value ->
                 send(parent, {:spooled, value})
                 :ok
               end)
             )

    assert body["kind"] == "token_rejected"

    assert body["message"] ==
             "board rejected the token; stop and report; command queued for replay"

    assert body["hint"] == "foreman help"
    assert_receive {:spooled, ^request}
    assert_receive :sent
    refute_received :sent
  end

  test "413 gives too_large and queues the original request" do
    request = request()

    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(Plug.Conn.put_status(conn, 413), %{})
    end)

    assert {0, body} = CLITransport.deliver(request, options(fn ^request -> :ok end))
    assert body["kind"] == "too_large"
    assert body["message"] == "command is too large; send less; command queued for replay"
    assert body["hint"] == "foreman help"
  end

  test "board down and spool down is not_saved" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :econnrefused))

    assert {0, %{"kind" => "not_saved"}} =
             CLITransport.deliver(request(), options(fn _ -> :error end))
  end

  for spool_result <- [:ok, :error] do
    test "reply timeout with spool #{spool_result} is unknown with the same id" do
      Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))
      request = request()

      assert {0, body} =
               CLITransport.deliver(request, options(fn ^request -> unquote(spool_result) end))

      assert body["kind"] == "unknown"
      assert body["hint"] == "foreman wait #{request["request_id"]}"
      assert body["request_id"] == request["request_id"]
      refute body["message"] =~ "not saved"
    end
  end

  test "422 preserves the board reason and fields" do
    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(Plug.Conn.put_status(conn, 422), %{
        error: "try_it_missing",
        message: "Try it first",
        stage: "committed",
        missing: ["try_it"],
        next_command: "foreman ask review_ui s-1",
        standing_answer: %{"answer" => "No"},
        expected_bases: ["main"]
      })
    end)

    assert {0, body} =
             CLITransport.deliver(request(), options(fn _ -> flunk("refusal spooled") end))

    assert body["kind"] == "refused"
    assert body["error"] == "try_it_missing"
    assert body["message"] =~ "Try it first"
    assert body["message"] =~ "try_it_missing"
    assert body["hint"] == "foreman ask review_ui s-1"
    assert body["missing"] == ["try_it"]
    assert body["stage"] == "committed"
    assert body["standing_answer"] == %{"answer" => "No"}
    assert body["expected_bases"] == ["main"]
  end

  for status <- [500, 503] do
    test "HTTP #{status} counts as sent" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(Plug.Conn.put_status(conn, unquote(status)), %{})
      end)

      assert {0, %{"kind" => "unknown"}} =
               CLITransport.deliver(request(), options(fn _ -> :error end))
    end
  end

  test "a closed connection is unknown" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :closed))

    assert {0, %{"kind" => "unknown"}} =
             CLITransport.deliver(request(), options(fn _ -> :error end))
  end

  for args <- [
        ["show", "s-1", "--overlay"],
        ["ls", "--overlay"],
        ["wait", "s-1", "--timeout", "0"]
      ] do
    test "successful read #{Enum.join(args, " ")} has no delivery kind or error diagnostics" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.json(conn, %{"state" => "pending"}) end)

      stderr =
        capture_io(:stderr, fn ->
          for suffix <- [[], ["--json"]] do
            output =
              capture_io(fn ->
                assert CLI.run(
                         unquote(args) ++ suffix,
                         options(fn _ -> flunk("read spooled") end)
                       ) == unquote(if hd(args) == "wait", do: 9, else: 0)
              end)

            assert Jason.decode!(output) == %{"state" => "pending"}
          end
        end)

      assert stderr == ""
    end
  end

  test "overlay show is unavailable and never queued" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :econnrefused))

    output =
      capture_io(fn ->
        assert CLI.run(
                 ["show", "s-1", "--overlay", "--json"],
                 options(fn _ -> flunk("read spooled") end)
               ) == 0
      end)

    assert Jason.decode!(output)["kind"] == "unavailable"
  end

  for action <- [
        "session_register",
        "session_capture",
        "coordinator_note",
        "coordinator",
        "session_activity",
        "session_resumed",
        "ask"
      ] do
    test "transient #{action} never queues after a timeout" do
      Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))
      request = Map.merge(request(), %{"action" => unquote(action), "transient" => true})

      assert {0, %{"kind" => "unavailable"}} =
               CLITransport.deliver(request, options(fn _ -> flunk("transient spooled") end))
    end
  end

  test "JSON failure has named fields and warning alias" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))

    output =
      capture_io(fn ->
        assert CLI.run(["ask", "decision", "s-1", "--json"], options(fn _ -> :error end)) == 5
      end)

    body = Jason.decode!(output)
    assert body["kind"] == "unknown"
    assert is_binary(body["request_id"])
    assert body["warning"] == body["message"]
    assert body["hint"] == "foreman wait #{body["request_id"]}"
  end

  test "plain failure prints error and hint on stderr and keeps the id on stdout" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))

    stderr =
      capture_io(:stderr, fn ->
        stdout =
          capture_io(fn ->
            assert CLI.run(["ask", "decision", "s-1"], options(fn _ -> :error end)) == 5
          end)

        assert {:ok, _} = Ecto.UUID.cast(String.trim(stdout))
        send(self(), {:stdout, String.trim(stdout)})
      end)

    assert_receive {:stdout, id}
    assert stderr =~ "error: command sent"
    assert stderr =~ "hint: foreman wait #{id}"
  end

  test "session hook failure has diagnostics and still exits zero without queuing" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))

    stderr =
      capture_io(:stderr, fn ->
        capture_io(fn ->
          assert CLI.run(
                   ["session-hook", "UserPromptSubmit", "s-1"],
                   options(fn _ -> flunk("hook spooled") end) ++ [hook_input: "{}"]
                 ) == 0
        end)
      end)

    assert stderr =~ "error: foreman unavailable; command was not queued"
    assert stderr =~ "hint: foreman help"
  end

  test "wait without --json keeps JSON stdout and prints failure diagnostics" do
    Req.Test.stub(__MODULE__, &Req.Test.transport_error(&1, :timeout))

    stderr =
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(
                     ["wait", "missing", "--timeout", "0"],
                     options(fn _ -> flunk("wait spooled") end)
                   ) == 10
          end)

        assert Jason.decode!(output)["kind"] == "unavailable"
      end)

    assert stderr =~ "error: foreman unavailable; command was not queued"
    assert stderr =~ "hint: foreman help"
  end

  test "usage retains exit zero with named JSON" do
    output = capture_io(fn -> assert CLI.run(["review", "--typo", "--json"]) == 0 end)

    assert %{
             "kind" => "usage",
             "message" => message,
             "warning" => message,
             "hint" => "foreman help"
           } = Jason.decode!(output)
  end

  test "group A and wait use named exit codes while other commands keep their codes" do
    uuid = Ecto.UUID.generate()
    body_file = Path.join(System.tmp_dir!(), "answer-#{uuid}.md")
    File.write!(body_file, "Answer body")
    on_exit(fn -> File.rm!(body_file) end)

    commands =
      [
        ["dispatch", "s-1", "--name", "build"],
        ["progress", "s-1", "working"],
        ["report", "s-1"],
        ["review", "s-1"],
        ["changes", "s-1", "fix"],
        ["commit", "s-1"],
        ["abandon", "s-1"],
        ["revive", "s-1"],
        ["attach", "s-1", "--epic", "s-e"],
        ["detach", "s-1", "--epic", "s-e"],
        ["ask", "decision", "s-1"],
        ["ask", "update", uuid],
        ["ask", "session_waiting", "s-1"],
        ["withdraw", uuid, "--reason", "done"],
        ["card-reply", uuid, "--text", "reply"],
        ["answer", "--question", "Why?", "--body-file", body_file],
        ["show", "s-1", "--overlay"],
        ["ls", "--overlay"],
        ["wait", uuid, "--timeout", "0"],
        [
          "session",
          "register",
          "--name",
          "test",
          "--workdir",
          "/tmp",
          "--harness",
          "pi",
          "--pane",
          "%999"
        ],
        ["note", "test", "--all-coordinators", "--actor", "claude", "--session", "test"]
      ] ++ Enum.map(~w(create spec approve ticket abandon revive), &["epic", &1, "s-e"])

    for args <- commands, prefix <- [[], ["--json"]] do
      strict =
        hd(args) in ["ask", "withdraw", "card-reply", "answer", "epic", "wait"] and
          Enum.take(args, 2) != ["ask", "session_waiting"]

      output =
        capture_io(fn ->
          assert CLI.run(prefix ++ args ++ ["--no-such-flag", "--json"]) ==
                   if(strict, do: 2, else: 0)
        end)

      assert Jason.decode!(output)["kind"] == "usage"

      if strict do
        output =
          capture_io(fn ->
            assert CLI.run(args ++ ["--json"],
                     clock: fn -> raise "clock unavailable" end,
                     monotonic_time: fn -> raise "clock unavailable" end
                   ) == 10
          end)

        assert Jason.decode!(output)["kind"] == "unavailable"
      end
    end

    for args <- commands,
        {reply, spool, kind} <- [
          {{200, %{"state" => "answered"}}, :ok, "saved"},
          {:missing_token, :ok, "token_missing"},
          {{422, %{"error" => "refused"}}, :ok, "refused"},
          {{401, %{}}, :ok, "token_rejected"},
          {{403, %{}}, :error, "token_rejected"},
          {{413, %{}}, :ok, "too_large"},
          {{409, %{"stage" => "queued", "allowed" => ["dispatch"]}}, :ok, "out_of_order"},
          {:econnrefused, :ok, "queued"},
          {:econnrefused, :error, "not_saved"},
          {:timeout, :error, "unknown"}
        ] do
      Req.Test.stub(__MODULE__, fn conn ->
        case reply do
          {status, body} -> Req.Test.json(Plug.Conn.put_status(conn, status), body)
          reason -> Req.Test.transport_error(conn, reason)
        end
      end)

      {:ok, %{request: parsed}} = CLI.parse(List.delete(args, "--overlay"))

      opts =
        options(fn _ ->
          if parsed["transient"] == true or parsed["action"] in ["show", "ls", "wait"],
            do: flunk("read or group C command spooled")

          spool
        end)

      opts =
        if reply == :missing_token,
          do: Keyword.put(opts, :http, fn _, _ -> {:error, :token_unavailable} end),
          else: opts

      group_a =
        hd(args) in ["ask", "withdraw", "card-reply", "answer", "epic"] and
          Enum.take(args, 2) != ["ask", "session_waiting"]

      expected =
        cond do
          hd(args) == "wait" and kind in ["queued", "not_saved", "unknown"] ->
            10

          group_a or hd(args) == "wait" ->
            %{
              "saved" => 0,
              "queued" => 0,
              "out_of_order" => 3,
              "refused" => 4,
              "unknown" => 5,
              "not_saved" => 6,
              "token_missing" => 7,
              "token_rejected" => 7,
              "too_large" => 8
            }[kind]

          kind == "out_of_order" and hd(args) != "ask" ->
            3

          true ->
            0
        end

      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(args ++ ["--json"], opts) == expected, inspect({args, kind})
          end)

        expected_kind =
          if kind in ["queued", "unknown", "not_saved"] and
               (parsed["transient"] == true or parsed["action"] in ["show", "ls", "wait"]),
             do: "unavailable",
             else: kind

        body = Jason.decode!(output)

        if kind == "saved" and parsed["action"] in ["show", "ls", "wait"] do
          refute Map.has_key?(body, "kind"), inspect({args, kind, output})
        else
          assert body["kind"] == expected_kind, inspect({args, kind, output})
        end

        if expected_kind != "saved" do
          assert is_binary(body["message"])
          assert body["warning"] == body["message"]

          assert String.starts_with?(
                   body["hint"],
                   if(kind == "token_missing", do: "zsh ", else: "foreman ")
                 )

          if parsed["action"] not in ["show", "ls", "wait"],
            do: assert({:ok, _} = Ecto.UUID.cast(body["request_id"]))
        end
      end)
    end
  end

  test "plain refused and out-of-order asks retain their request id" do
    for {status, body, code} <- [
          {422, %{"error" => "no"}, 4},
          {409, %{"stage" => "queued", "allowed" => ["dispatch"]}, 3}
        ] do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(Plug.Conn.put_status(conn, status), body)
      end)

      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(["ask", "decision", "s-1"], options(fn _ -> flunk("spooled") end)) ==
                     code
          end)

        assert [id] =
                 Regex.run(
                   ~r/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/,
                   output
                 )

        assert {:ok, _} = Ecto.UUID.cast(id)
      end)
    end
  end

  defp request,
    do: %{
      "action" => "ask",
      "request_kind" => "decision",
      "id" => "s-1",
      "request_id" => Ecto.UUID.generate()
    }

  defp options(spool) do
    clock = :atomics.new(1, [])

    [
      req_options: [plug: {Req.Test, __MODULE__}],
      spool: spool,
      clock: fn -> :atomics.get(clock, 1) end,
      sleep: fn ms -> :atomics.add(clock, 1, ms) end
    ]
  end
end
