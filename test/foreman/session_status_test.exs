defmodule Foreman.SessionStatusTest do
  use ExUnit.Case, async: true

  alias Foreman.SessionStatus

  defp observation(attrs) do
    Map.merge(
      %{
        harness: nil,
        title: "",
        command: "node",
        screen: "",
        report: nil,
        activity: %{mark: "42", at: 1_000},
        now: 1_119
      },
      attrs
    )
  end

  @screens Path.expand("../fixtures/session_status", __DIR__)

  test "a live rule wins over the idle title and recent activity" do
    assert %{status: :waiting, kind: :permission, signal: :rule, rule_id: "bash_permission"} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "✳ Task",
                 screen: File.read!(Path.join(@screens, "bash_permission.txt"))
               })
             )
  end

  test "a spinner wins over an old dialog" do
    assert %{status: :working, signal: :title, rule_id: nil, matched_lines: []} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "◐ Task",
                 screen: File.read!(Path.join(@screens, "bash_permission.txt"))
               })
             )
  end

  test "quoted dialogs on an idle screen give idle" do
    assert %{status: :idle, signal: :title} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "✳ Task",
                 screen: File.read!(Path.join(@screens, "quoted_idle.txt"))
               })
             )
  end

  for {harness, command} <- [{"claude", "zsh"}, {nil, "node"}, {"pi", "node"}] do
    test "#{inspect(harness)} / #{command} ignores prompt rules" do
      assert %{status: :working, signal: :activity} =
               SessionStatus.decide(
                 observation(%{
                   harness: unquote(harness),
                   command: unquote(command),
                   title: "✳ Task",
                   screen: File.read!(Path.join(@screens, "bash_permission.txt"))
                 })
               )
    end
  end

  test "a rule also works with an unknown title" do
    assert %{status: :waiting, signal: :rule} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 screen: File.read!(Path.join(@screens, "question.txt"))
               })
             )
  end

  for {state, kind} <- [
        {:working, nil},
        {:idle, nil},
        {:waiting, :permission},
        {:waiting, :question},
        {:waiting, :usage_limit}
      ],
      harness <- ["claude", "pi"] do
    test "fresh #{state}/#{kind} report for #{harness} wins over title and rules" do
      report = %{state: unquote(state), kind: unquote(kind), seq: 7, at: 1_001}

      assert %{
               status: unquote(state),
               kind: unquote(kind),
               signal: :report,
               rule_id: nil,
               matched_lines: []
             } =
               SessionStatus.decide(
                 observation(%{
                   harness: unquote(harness),
                   title: "◐ Task",
                   report: report,
                   screen: File.read!(Path.join(@screens, "bash_permission.txt"))
                 })
               )
    end
  end

  for at <- [999, 1_000] do
    test "report at #{at} is not newer than the last screen change" do
      assert %{status: :idle, signal: :title} =
               SessionStatus.decide(
                 observation(%{
                   harness: "claude",
                   title: "✳ Task",
                   report: %{state: :working, kind: nil, seq: 8, at: unquote(at)}
                 })
               )
    end
  end

  test "title changes also make a report stale" do
    assert %{status: :idle, signal: :title} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "✳ Task",
                 title_changed_at: 1_002,
                 report: %{state: :working, kind: nil, seq: 8, at: 1_001}
               })
             )
  end

  for harness <- [nil, "codex"] do
    test "#{inspect(harness)} ignores even fresh reports" do
      assert %{status: :working, signal: :activity} =
               SessionStatus.decide(
                 observation(%{
                   harness: unquote(harness),
                   report: %{state: :idle, kind: nil, seq: 8, at: 1_001}
                 })
               )
    end
  end

  for glyph <- ["⠁", "⣿", "◐", "◑", "◒", "◓"] do
    test "#{glyph} at the start of a Claude title means working" do
      result =
        SessionStatus.decide(
          observation(%{harness: "claude", title: unquote(glyph) <> " Task", now: 2_000})
        )

      assert %{status: :working, signal: :title, kind: nil, rule_id: nil, matched_lines: []} =
               result
    end
  end

  test "the idle title beats recent activity" do
    assert %{status: :idle, signal: :title} =
             SessionStatus.decide(observation(%{harness: "claude", title: "✳ Task"}))
  end

  for title <- ["x ⠁ Task", "⠁Task", "✳Task", "✻ Task", ""] do
    test "#{inspect(title)} is not a status title" do
      assert %{status: :working, signal: :activity} =
               SessionStatus.decide(observation(%{harness: "claude", title: unquote(title)}))
    end
  end

  for harness <- [nil, "pi", "codex"], command <- ["node", "bash"] do
    test "#{inspect(harness)} running #{command} ignores Claude titles" do
      assert %{status: :working, signal: :activity} =
               SessionStatus.decide(
                 observation(%{
                   harness: unquote(harness),
                   command: unquote(command),
                   title: "✳ Task"
                 })
               )
    end
  end

  for command <- [
        "sh",
        "bash",
        "zsh",
        "fish",
        "dash",
        "ksh",
        "tcsh",
        "csh",
        "nu",
        "pwsh",
        "/bin/bash",
        "-zsh"
      ] do
    test "shell #{command} ignores the title" do
      assert %{status: :idle, signal: :activity} =
               SessionStatus.decide(
                 observation(%{
                   harness: "claude",
                   command: unquote(command),
                   title: "⠁ Task",
                   now: 2_000
                 })
               )
    end
  end

  for {seconds, status} <- [{119, :working}, {120, :idle}, {121, :idle}] do
    test "activity becomes #{status} after #{seconds} seconds" do
      assert SessionStatus.decide(observation(%{now: 1_000 + unquote(seconds)})) ==
               %{
                 status: unquote(status),
                 kind: nil,
                 signal: :activity,
                 rule_id: nil,
                 matched_lines: []
               }
    end
  end
end
