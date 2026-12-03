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

  for file <-
        ~w(idle_after_turn idle_suggestion idle_background_shell idle_background_agent quoted_interrupt_idle) do
    test "#{file} is idle despite recent activity" do
      assert %{status: :idle, signal: :screen, rule_id: nil} =
               SessionStatus.decide(
                 observation(%{
                   harness: "claude",
                   title: "✳ Task",
                   screen: File.read!(Path.join(@screens, unquote(file) <> ".txt"))
                 })
               )
    end
  end

  test "a working footer beats the star title" do
    assert %{status: :working, signal: :rule, rule_id: "working", kind: nil} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "✳ Task",
                 screen: File.read!(Path.join(@screens, "working_spinner.txt"))
               })
             )
  end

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
    assert %{status: :idle, signal: :screen} =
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
      assert %{status: :working, signal: :activity} =
               SessionStatus.decide(
                 observation(%{
                   harness: "claude",
                   title: "✳ Task",
                   report: %{state: :working, kind: nil, seq: 8, at: unquote(at)}
                 })
               )
    end
  end

  test "title changes alone do not make a report stale" do
    assert %{status: :working, signal: :report} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 title: "✳ Task",
                 title_changed_at: 1_002,
                 report: %{state: :working, kind: nil, seq: 8, at: 1_001}
               })
             )
  end

  test "a screen change makes a report stale even when the activity mark is unchanged" do
    assert %{status: :working, signal: :activity} =
             SessionStatus.decide(
               observation(%{
                 harness: "claude",
                 screen_changed_at: 1_002,
                 report: %{state: :idle, kind: nil, seq: 8, at: 1_001}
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

  test "the star title alone is not an idle signal" do
    assert %{status: :working, signal: :activity} =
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
