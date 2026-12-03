defmodule Foreman.SessionStatusRulesTest do
  use ExUnit.Case, async: true

  alias Foreman.SessionStatusRules

  @screens Path.expand("../fixtures/session_status", __DIR__)

  @manifest @screens |> Path.join("manifest.json") |> File.read!() |> Jason.decode!()

  for fixture <- @manifest do
    test "saved screen #{fixture["file"]} has its recorded decision" do
      fixture = unquote(Macro.escape(fixture))
      screen = File.read!(Path.join(@screens, fixture["file"]))
      result = SessionStatusRules.match(screen)
      assert (result && result.rule_id) == fixture["rule_id"]
      assert String.trim(File.read!(Path.join(@screens, fixture["title_file"]))) != ""

      if fixture["negative"] do
        assert SessionStatusRules.match(File.read!(Path.join(@screens, fixture["negative"]))) ==
                 nil

        colored = "\e[32m" <> String.replace(screen, "\n", "\e[0m\n\e[32m") <> "\e[0m"
        assert SessionStatusRules.match(colored) == result
      end
    end
  end

  test "every rule has real positive and negative screens for its recorded version" do
    rules =
      File.read!(Path.expand("../../priv/session_status_rules.json", __DIR__)) |> Jason.decode!()

    for rule <- rules do
      assert Enum.any?(@manifest, fn fixture ->
               fixture["rule_id"] == rule["id"] and fixture["negative"] != nil and
                 fixture["claude_code_version"] == rule["claude_code_version"]
             end)
    end
  end

  test "a timer above the prompt box is working even without the interrupt footer" do
    screen = File.read!(Path.join(@screens, "working_timer_only.txt"))
    assert %{status: :working, rule_id: "working_spinner"} = SessionStatusRules.match(screen)
  end

  test "a tool permission matches its live region" do
    screen = File.read!(Path.join(@screens, "tool_permission.txt"))

    assert %{
             status: :waiting,
             kind: :permission,
             signal: :rule,
             rule_id: "tool_permission",
             matched_lines: lines
           } = SessionStatusRules.match(screen)

    assert Enum.any?(lines, &String.contains?(&1, "Do you want to create demo.txt?"))
    refute Enum.any?(lines, &String.contains?(&1, "Claude Code v"))
  end

  test "Bash permission is distinct from tool permission" do
    assert %{status: :waiting, kind: :permission, rule_id: "bash_permission"} =
             SessionStatusRules.match(File.read!(Path.join(@screens, "bash_permission.txt")))
  end

  test "a question with options reads the bottom lines, including its selection footer" do
    assert %{status: :waiting, kind: :question, rule_id: "question", matched_lines: lines} =
             SessionStatusRules.match(File.read!(Path.join(@screens, "question.txt")))

    assert Enum.any?(lines, &String.contains?(&1, "Type something."))
  end

  test "plan approval waits on permission" do
    assert %{status: :waiting, kind: :permission, rule_id: "plan_approval"} =
             SessionStatusRules.match(File.read!(Path.join(@screens, "plan_approval.txt")))
  end

  test "MCP input waits on a question, not tool permission" do
    assert %{status: :waiting, kind: :question, rule_id: "mcp_input"} =
             SessionStatusRules.match(File.read!(Path.join(@screens, "mcp_input.txt")))

    assert SessionStatusRules.match(File.read!(Path.join(@screens, "mcp_quoted_idle.txt"))) == nil
  end

  test "MCP tool permission is a tool permission" do
    assert %{status: :waiting, kind: :permission, rule_id: "tool_permission"} =
             SessionStatusRules.match(File.read!(Path.join(@screens, "mcp_tool_permission.txt")))
  end

  for file <- ["tool_permission", "bash_permission", "mcp_tool_permission"] do
    test "#{file} remains waiting when No is selected" do
      screen = File.read!(Path.join(@screens, unquote(file) <> ".txt"))

      screen =
        screen
        |> String.replace("❯ 1. Yes", "  1. Yes")
        |> String.replace(~r/   (\d+\. No)/, " ❯ \\1")

      assert %{kind: :permission, signal: :rule} = SessionStatusRules.match(screen)
    end
  end

  test "a permission needs a live horizontal boundary, not an unbounded transcript" do
    screen =
      File.read!(Path.join(@screens, "tool_permission.txt")) |> String.replace(~r/^─+\n/mu, "")

    assert SessionStatusRules.match(screen) == nil
  end

  test "quoted permission text on an idle screen does not match" do
    assert SessionStatusRules.match(File.read!(Path.join(@screens, "quoted_idle.txt"))) == nil
  end
end
