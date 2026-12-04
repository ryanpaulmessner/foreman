defmodule Foreman.CLIHelpTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  test "every command has both local help forms" do
    for {name, _, _, _} <- Foreman.CLIHelp.commands() do
      args = String.split(name)
      caller = self()

      opts = [
        http: fn request, _ ->
          send(caller, {:board, request})
          {:ok, %{status: 200, body: %{}}}
        end,
        spool: fn request ->
          send(caller, {:spool, request})
          :ok
        end,
        cwd: "/does/not/exist"
      ]

      expected = capture_io(fn -> assert Foreman.CLI.run(["help" | args], opts) == 0 end)
      assert expected =~ "Usage: foreman #{name}"

      flag_lines = expected |> String.split("\n") |> Enum.filter(&String.starts_with?(&1, "  --"))
      assert flag_lines == Enum.uniq(flag_lines), "repeated flag line in #{name} help"
      flag_names = Enum.map(flag_lines, &(&1 |> String.trim() |> String.split() |> hd()))
      assert flag_names == Enum.uniq(flag_names), "repeated flag name in #{name} help"
      assert Enum.count(flag_names, &(&1 == "--help")) == 1

      assert capture_io(fn -> assert Foreman.CLI.run(args ++ ["--help"], opts) == 0 end) ==
               expected

      refute_received {:board, _}
      refute_received {:spool, _}
    end

    assert capture_io(fn -> assert Foreman.CLI.run(["help"]) == 0 end) =~
             "Usage: foreman <command>"
  end

  test "flag table matches every OptionParser declaration in both directions" do
    for {group, path} <- [
          board: "cli",
          tickets: "ticket_cli",
          answer: "answer_cli",
          doc: "doc_cli",
          adopt: "adopt_cli",
          session_explain: "session_explain_cli"
        ] do
      source = File.read!("lib/foreman/#{path}.ex")
      ast = Code.string_to_quoted!(source)

      {_, declarations} =
        Macro.prewalk(ast, [], fn
          {:@, _, [{:switches, _, [value]}]} = node, acc ->
            {node, [value | acc]}

          {{:., _, [{:__aliases__, _, [:OptionParser]}, :parse]}, _, [_, [strict: value]]} = node,
          acc
          when is_list(value) ->
            {node, [value | acc]}

          node, acc ->
            {node, acc}
        end)

      accepted =
        declarations
        |> List.flatten()
        |> Enum.map(fn {k, v} -> {k |> to_string() |> String.replace("_", "-"), to_string(v)} end)
        |> MapSet.new()

      documented =
        Foreman.CLIHelp.flags(group) |> Enum.map(fn {k, v, _} -> {k, v} end) |> MapSet.new()

      assert accepted == documented,
             "#{path}: undocumented #{inspect(MapSet.difference(accepted, documented))}; stale #{inspect(MapSet.difference(documented, accepted))}"
    end

    source = File.read!("lib/foreman/coordinator_cli.ex")

    accepted =
      Regex.scan(~r/def parse\(\["(--[a-z-]+)"/, source)
      |> Enum.map(fn [_, flag] -> String.trim_leading(flag, "--") end)
      |> Enum.sort()

    assert accepted ==
             Foreman.CLIHelp.flags(:coordinator) |> Enum.map(&elem(&1, 0)) |> Enum.sort()
  end

  test "all argv parsers and event verbs are represented" do
    paths =
      Path.wildcard("lib/**/*.ex")
      |> Enum.filter(&(File.read!(&1) =~ "OptionParser.parse"))
      |> Enum.sort()

    assert paths ==
             Enum.sort(
               ~w(lib/foreman/cli.ex lib/foreman/ticket_cli.ex lib/foreman/answer_cli.ex lib/foreman/doc_cli.ex lib/foreman/adopt_cli.ex lib/foreman/session_explain_cli.ex)
             )

    names = Enum.map(Foreman.CLIHelp.commands(), &elem(&1, 0))
    ast = Code.string_to_quoted!(File.read!("lib/foreman/cli.ex"))

    {_, events} =
      Macro.prewalk(ast, [], fn
        {:@, _, [{kind, _, [{:%{}, _, pairs}]}]} = node, acc when kind in [:ticket, :epic] ->
          prefix = if kind == :epic, do: "epic ", else: ""
          {node, acc ++ Enum.map(pairs, fn {key, _} -> prefix <> key end)}

        node, acc ->
          {node, acc}
      end)

    assert events != []
    assert events -- names == []
    source = File.read!("lib/foreman/ticket_cli.ex")
    [_, verbs] = Regex.run(~r/@verbs ~w\(([^)]+)\)/, source)
    assert String.split(verbs) -- names == []
    assert Foreman.CoordinatorCLI.parse(["--fresh"]) == {:ok, :fresh}

    assert {:ok, {:adopt, _}} =
             Foreman.CoordinatorCLI.parse(["--adopt", "00000000-0000-4000-8000-000000000001"])
  end

  test "legacy reference examples still parse without stricter flags" do
    examples = Regex.scan(~r/`board ([^`]+)`/, File.read!("docs/sessions/bb-cli.md"))
    assert length(examples) == 18

    for [_, example] <- examples do
      args = OptionParser.split(example)
      args = if hd(args) == "dispatch", do: args ++ ["--name", "example"], else: args
      assert {:ok, _} = Foreman.CLI.parse(args)
    end
  end

  test "generated reference is present and current" do
    reference = Foreman.CLIHelp.reference()
    assert reference =~ "<!-- BEGIN GENERATED CLI HELP -->"
    assert File.read!("docs/sessions/bb-cli.md") =~ reference
  end

  test "Markdown check reports unknown commands and flags with source locations" do
    file = "test/fixtures/cli-help/unknown.md"
    output = capture_io(fn -> assert Foreman.CLI.run(["help", "--check", file]) == 2 end)

    assert output ==
             "#{file}:2: unknown command: mystery\n#{file}:5: unknown flag for ask review_ui: --no-such-flag\n"
  end

  test "nested help names resolve the whole command path" do
    for name <- ["ask review_ui", "ask decision", "doc path note"] do
      args = String.split(name)
      output = capture_io(fn -> assert Foreman.CLI.run(["help" | args]) == 0 end)
      assert output =~ "Usage: foreman #{name}"
      assert capture_io(fn -> assert Foreman.CLI.run(args ++ ["--help"]) == 0 end) == output
    end
  end

  test "known Markdown examples pass without executing commands" do
    assert capture_io(fn ->
             assert Foreman.CLI.run(["help", "--check", "test/fixtures/cli-help/known.md"]) == 0
           end) == ""
  end

  test "checker preserves continuation line numbers and checks help targets" do
    file = "test/fixtures/cli-help/edge-cases.md"

    assert Foreman.CLIExampleCheck.check([file]) == [
             "#{file}:1: unknown command: missing",
             "#{file}:4: unknown flag for ask decision: --unknown-one",
             "#{file}:5: unknown flag for ask decision: --unknown-two",
             "#{file}:6: unknown command: session missing",
             "#{file}:7: unknown flag for coordinator: -x",
             "#{file}:10: unknown command: imaginary",
             "#{file}:11: unknown command: imaginary",
             "#{file}:12: unknown flag for coordinator: --no-fresh",
             "#{file}:13: unknown flag for show: --no-overlay",
             "#{file}:14: unknown flag for help: --no-check"
           ]
  end

  test "help after the end-of-options marker remains positional text" do
    caller = self()

    output =
      capture_io(fn ->
        assert Foreman.CLI.run(["progress", "fm-1", "--", "--help"],
                 http: fn request, _ ->
                   send(caller, {:request, request})
                   {:ok, %{status: 200, body: %{"stage" => "building"}}}
                 end
               ) == 0
      end)

    assert output == "stage: building\n"
    assert_received {:request, %{"payload" => %{"body" => "--help"}}}
  end

  test "missing check inputs fail with a diagnostic" do
    file = "/does/not/exist/foreman-help.md"

    assert capture_io(fn -> assert Foreman.CLI.run(["help", "--check", file]) == 2 end) =~
             "#{file}:1: cannot read file:"

    assert capture_io(fn -> assert Foreman.CLI.run(["help", "--check"]) == 2 end) =~
             "requires at least one file"
  end

  test "current CLI reference examples stay current" do
    files = [
      "README.md",
      "AGENTS.md",
      "docs/sessions/bb-cli.md",
      "docs/session-status-decision.md",
      "docs/sessions/bb-rename.md",
      "docs/sessions/fm-adopt.md"
    ]

    assert Foreman.CLIExampleCheck.check(files) == []
  end

  test "session report appears in all three help forms with its report flags" do
    assert capture_io(fn -> assert Foreman.CLI.run(["help"]) == 0 end) =~ "session report"
    assert capture_io(fn -> assert Foreman.CLI.run(~w(help session)) == 0 end) =~ "report"

    output =
      capture_io(fn -> assert Foreman.CLI.run(~w(help session report)) == 0 end)

    assert output =~ "Usage: foreman session report --state"
    for flag <- ~w(state kind seq started-at session json), do: assert(output =~ "--#{flag}")
    assert capture_io(fn -> assert Foreman.CLI.run(~w(session report --help)) == 0 end) == output
  end

  test "session explain help describes live names and offline flags" do
    output = capture_io(fn -> assert Foreman.CLI.run(["help", "session", "explain"]) == 0 end)
    assert output =~ "saved screen"
    assert output =~ "Usage: foreman session explain <name> [--json]"
    assert output =~ "--file <screen.txt>"
    for flag <- ~w(file title harness command json help), do: assert(output =~ "--#{flag}")
    refute output =~ "--project"
    refute output =~ "--pane"
  end

  test "checker validates local executable examples as well as PATH invocations" do
    file = "test/fixtures/cli-help/local-executable.md"

    assert Foreman.CLIExampleCheck.check([file]) == [
             "#{file}:2: unknown flag for session explain: --no-such-flag"
           ]
  end

  test "help ask is offline and lists accepted flags" do
    output =
      capture_io(fn ->
        assert Foreman.CLI.run(["help", "ask"],
                 http: fn _, _ -> flunk("help contacted board") end
               ) == 0
      end)

    assert output =~ "Usage: foreman ask"
    assert output =~ "--question"
    assert output =~ "--force-with-lease"
    assert output =~ "Exit codes:"
  end
end
