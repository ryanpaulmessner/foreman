defmodule Foreman.SessionExplainCLITest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  alias Foreman.{CLI, SessionStatus}

  @screens Path.expand("../fixtures/session_status", __DIR__)

  @tag :tmp_dir
  test "a non-UTF-8 file returns an error instead of a successful warning", %{tmp_dir: dir} do
    file = Path.join(dir, "screen.txt")
    File.write!(file, <<255>>)

    args = [
      "session",
      "explain",
      "--file",
      file,
      "--title",
      "✳ Task",
      "--harness",
      "claude",
      "--json"
    ]

    output = capture_io(fn -> assert CLI.run(args) == 1 end)
    assert %{"error" => "Screen must be UTF-8 text"} = Jason.decode!(output)
  end

  test "missing files and invalid arguments fail without falling through to the board" do
    for args <- [
          [],
          ["some-session", "extra"],
          ["--unknown"],
          ["--file", "missing-screen", "--title", "", "--harness", "claude"],
          [
            "--file",
            Path.join(@screens, "question.txt"),
            "--title",
            "✳ Task",
            "--harness",
            "codex"
          ]
        ] do
      output =
        capture_io(fn -> assert CLI.run(["session", "explain" | args] ++ ["--json"]) == 1 end)

      assert %{"error" => message} = Jason.decode!(output)
      assert is_binary(message)
      refute output =~ "warning"
    end
  end

  test "live explain requests the board and prints text and JSON" do
    response = %{
      "status" => "waiting",
      "kind" => "permission",
      "signal" => "rule",
      "signal_order" => 3,
      "rule_id" => "bash_permission",
      "title" => "Claude",
      "matched_lines" => ["Do you want to proceed?", "❯ 1. Yes"]
    }

    http = fn request, _ ->
      assert request["action"] == "session_explain"
      assert request["name"] == "build-one"
      {:ok, %{status: 200, body: response}}
    end

    text =
      capture_io(fn -> assert CLI.run(["session", "explain", "build-one"], http: http) == 0 end)

    assert text =~ "Signal: 3 (rule)"
    assert text =~ "Rule: bash_permission"
    assert text =~ "❯ 1. Yes"

    json =
      capture_io(fn ->
        assert CLI.run(["session", "explain", "build-one", "--json"], http: http) == 0
      end)

    assert Jason.decode!(json) == response
  end

  test "live explain is never queued when the board is down" do
    output =
      capture_io(fn ->
        assert CLI.run(["session", "explain", "build-one", "--json"],
                 http: fn _, _ -> {:error, :not_sent} end,
                 spool: fn _ -> flunk("a read must never spool") end
               ) == 0
      end)

    assert %{"kind" => "unavailable", "warning" => warning} = Jason.decode!(output)
    assert warning =~ "command was not queued"
  end

  test "the current command can exclude Claude title and rule signals" do
    args = [
      "session",
      "explain",
      "--file",
      Path.join(@screens, "question.txt"),
      "--title",
      "✳ Task",
      "--harness",
      "claude",
      "--command",
      "zsh",
      "--json"
    ]

    output = capture_io(fn -> assert CLI.run(args) == 0 end)

    assert %{
             "status" => "working",
             "signal" => "activity",
             "signal_order" => 5,
             "matched_lines" => []
           } = Jason.decode!(output)
  end

  for {file, status, kind, signal, order, rule} <- [
        {"bash_permission", :waiting, :permission, :rule, 3, "bash_permission"},
        {"question", :waiting, :question, :rule, 3, "question"},
        {"quoted_idle", :idle, nil, :screen, 4, nil},
        {"working_spinner", :working, nil, :rule, 2, "working"}
      ] do
    test "text and JSON explain #{file} the same way as the pure decision" do
      file = Path.join(@screens, unquote(file) <> ".txt")
      title = "✳ Task"
      args = ["session", "explain", "--file", file, "--title", title, "--harness", "claude"]

      result =
        SessionStatus.decide(%{
          harness: "claude",
          title: title,
          command: "claude",
          screen: File.read!(file),
          report: nil,
          activity: %{mark: nil, at: 0},
          now: 0
        })

      assert result.status == unquote(status)
      assert result.kind == unquote(kind)
      assert result.signal == unquote(signal)
      assert result.rule_id == unquote(rule)

      output = capture_io(fn -> assert CLI.run(args ++ ["--json"]) == 0 end)
      assert output =~ "\"status\""
      json = Jason.decode!(output)

      assert Map.take(json, ~w(status kind signal rule_id matched_lines)) ==
               Jason.decode!(Jason.encode!(result))

      assert json["title"] == title
      assert json["signal_order"] == unquote(order)

      text = capture_io(fn -> assert CLI.run(args) == 0 end)
      assert text =~ "Status: #{unquote(status)}\n"
      assert text =~ "Kind: #{unquote(kind) || "none"}\n"
      assert text =~ "Signal: #{unquote(order)} (#{unquote(signal)})\n"
      assert text =~ "Rule: #{unquote(rule) || "none"}\n"
      assert text =~ "Title: #{title}\n"
      assert text =~ "Matched lines:\n"
      for line <- result.matched_lines, do: assert(text =~ line)
    end
  end
end
