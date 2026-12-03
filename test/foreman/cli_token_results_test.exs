defmodule Foreman.CLITokenResultsTest do
  use ExUnit.Case, async: false
  import ExUnit.CaptureIO
  import ExUnit.CaptureLog
  alias Foreman.{CLI, CLITransport}

  setup do
    path = Path.join(System.tmp_dir!(), "token-results-#{Ecto.UUID.generate()}")
    File.write!(path, "  test-only-secret-token-value\n")
    old_config = Application.get_env(:foreman, :token_file)
    old_env = System.get_env("FOREMAN_TOKEN_FILE")
    Application.put_env(:foreman, :token_file, path)
    System.delete_env("FOREMAN_TOKEN_FILE")

    on_exit(fn ->
      File.rm!(path)

      if old_config,
        do: Application.put_env(:foreman, :token_file, old_config),
        else: Application.delete_env(:foreman, :token_file)

      if old_env,
        do: System.put_env("FOREMAN_TOKEN_FILE", old_env),
        else: System.delete_env("FOREMAN_TOKEN_FILE")
    end)

    %{path: path}
  end

  test "no token path gives token_missing on overlay show without contacting the board" do
    Application.delete_env(:foreman, :token_file)
    Req.Test.stub(__MODULE__, fn _ -> flunk("HTTP sent without a token") end)

    output =
      capture_io(fn ->
        assert CLI.run(
                 ["show", "s-1", "--overlay", "--json"],
                 options(fn _ -> flunk("read spooled") end)
               ) == 0
      end)

    assert %{
             "kind" => "token_missing",
             "message" => message,
             "warning" => message,
             "hint" => "zsh -i -c 'foreman ...'"
           } = Jason.decode!(output)

    assert message == "FOREMAN_TOKEN_FILE is unset or unreadable; command was not queued"
    refute Map.has_key?(Jason.decode!(output), "request_id")
  end

  for source <- [:unset, :unreadable, :empty] do
    for saved <- [:ok, :error] do
      test "#{source} token with spool #{saved} names the cause and queue outcome", %{path: path} do
        case unquote(source) do
          :unset -> Application.delete_env(:foreman, :token_file)
          :unreadable -> Application.put_env(:foreman, :token_file, System.tmp_dir!())
          :empty -> File.write!(path, "")
        end

        Req.Test.stub(__MODULE__, fn _ -> flunk("HTTP sent without a token") end)
        request = request()
        parent = self()

        assert {0, body} =
                 CLITransport.deliver(
                   request,
                   options(fn value ->
                     send(parent, {:spooled, value})
                     unquote(saved)
                   end)
                 )

        assert body["kind"] == "token_missing"

        assert body["message"] ==
                 "FOREMAN_TOKEN_FILE is unset or unreadable; " <>
                   unquote(
                     if saved == :ok,
                       do: "command queued for replay",
                       else: "command was not queued"
                   )

        assert body["request_id"] == request["request_id"]
        assert_receive {:spooled, ^request}
      end
    end
  end

  for {status, kind, reason} <- [
        {401, "token_rejected", "board rejected the token; stop and report; "},
        {403, "token_rejected", "board rejected the token; stop and report; "},
        {413, "too_large", "command is too large; send less; "}
      ],
      saved <- [:ok, :error],
      after_timeout <- [false, true] do
    test "HTTP #{status}, spool #{saved}, after timeout #{after_timeout} is final" do
      parent = self()
      attempts = :atomics.new(1, [])

      Req.Test.stub(__MODULE__, fn conn ->
        attempt = :atomics.add_get(attempts, 1, 1)

        if unquote(after_timeout) and attempt == 1,
          do: Req.Test.transport_error(conn, :timeout),
          else: Req.Test.json(Plug.Conn.put_status(conn, unquote(status)), %{})
      end)

      request = request()

      assert {0, body} =
               CLITransport.deliver(
                 request,
                 options(fn value ->
                   send(parent, {:spooled, value})
                   unquote(saved)
                 end)
               )

      assert body["kind"] == unquote(kind)

      assert body["message"] ==
               unquote(reason) <>
                 unquote(
                   if saved == :ok,
                     do: "command queued for replay",
                     else: "command was not queued"
                 )

      assert body["hint"] == "foreman help"
      assert body["warning"] == body["message"]
      assert body["request_id"] == request["request_id"]
      assert :atomics.get(attempts, 1) == unquote(if after_timeout, do: 2, else: 1)
      assert_receive {:spooled, ^request}
      refute_received {:spooled, _}
    end
  end

  for status <- [401, 403, 413], action <- ["show", "ls", "wait", "session_register"] do
    test "HTTP #{status} never queues #{action}" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(Plug.Conn.put_status(conn, unquote(status)), %{})
      end)

      request = Map.merge(request(), %{"action" => unquote(action), "transient" => true})
      assert {0, body} = CLITransport.deliver(request, options(fn _ -> flunk("spooled") end))
      assert body["kind"] == unquote(if status == 413, do: "too_large", else: "token_rejected")
      assert body["message"] =~ "command was not queued"
    end
  end

  for {cause, kind, message, hint} <- [
        {:missing, "token_missing",
         "FOREMAN_TOKEN_FILE is unset or unreadable; command queued for replay",
         "zsh -i -c 'foreman ...'"},
        {403, "token_rejected",
         "board rejected the token; stop and report; command queued for replay", "foreman help"},
        {413, "too_large", "command is too large; send less; command queued for replay",
         "foreman help"}
      ] do
    test "#{kind} has JSON fields and plain stderr lines" do
      if unquote(cause) == :missing, do: Application.delete_env(:foreman, :token_file)

      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(Plug.Conn.put_status(conn, unquote(cause)), %{})
      end)

      opts = options(fn _ -> :ok end)

      stderr =
        capture_io(:stderr, fn ->
          output =
            capture_io(fn ->
              assert CLI.run(["ask", "decision", "s-1", "--json"], opts) ==
                       unquote(if kind == "too_large", do: 8, else: 7)
            end)

          assert %{
                   "kind" => unquote(kind),
                   "message" => unquote(message),
                   "warning" => unquote(message),
                   "hint" => unquote(hint),
                   "request_id" => id
                 } = Jason.decode!(output)

          assert {:ok, _} = Ecto.UUID.cast(id)
        end)

      assert stderr == ""

      stderr =
        capture_io(:stderr, fn ->
          stdout =
            capture_io(fn ->
              assert CLI.run(["ask", "decision", "s-1"], opts) ==
                       unquote(if kind == "too_large", do: 8, else: 7)
            end)

          assert {:ok, _} = Ecto.UUID.cast(String.trim(stdout))
        end)

      assert stderr == "error: " <> unquote(message) <> "\nhint: " <> unquote(hint) <> "\n"
    end
  end

  test "token, file content and path stay out of output and logs even in a rejection body", %{
    path: path
  } do
    content = File.read!(path)
    token = String.trim(content)

    for status <- [401, 403, 413, :missing] do
      if status == :missing, do: File.rm!(path)

      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(Plug.Conn.put_status(conn, status), %{
          "error" => token,
          "message" => content,
          "next_command" => path
        })
      end)

      log =
        capture_log(fn ->
          stderr =
            capture_io(:stderr, fn ->
              for suffix <- [[], ["--json"]] do
                stdout =
                  capture_io(fn ->
                    assert CLI.run(["ask", "decision", "s-1"] ++ suffix, options(fn _ -> :ok end)) ==
                             if(status == 413, do: 8, else: 7)
                  end)

                for secret <- [token, content, path], do: refute(stdout =~ secret)
              end
            end)

          for secret <- [token, content, path], do: refute(stderr =~ secret)
        end)

      for secret <- [token, content, path], do: refute(log =~ secret)
    end

    File.write!(path, content)
  end

  test "missing token on a transient write never spools" do
    Application.delete_env(:foreman, :token_file)
    Req.Test.stub(__MODULE__, fn _ -> flunk("HTTP sent without a token") end)
    request = Map.put(request(), "transient", true)
    assert {0, body} = CLITransport.deliver(request, options(fn _ -> flunk("spooled") end))
    assert body["kind"] == "token_missing"
    assert body["message"] == "FOREMAN_TOKEN_FILE is unset or unreadable; command was not queued"
  end

  test "invalid_video remains refused with the board reason" do
    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(Plug.Conn.put_status(conn, 422), %{"error" => "invalid_video"})
    end)

    assert {0, body} =
             CLITransport.deliver(request(), options(fn _ -> flunk("refusal spooled") end))

    assert body["kind"] == "refused"
    assert body["error"] == "invalid_video"
    assert body["message"] =~ "invalid_video"
  end

  defp request,
    do: %{"action" => "ask", "request_kind" => "decision", "request_id" => Ecto.UUID.generate()}

  defp options(spool),
    do: [
      url: "http://127.0.0.1:1",
      req_options: [plug: {Req.Test, __MODULE__}],
      spool: spool,
      sleep: fn _ -> :ok end
    ]
end
