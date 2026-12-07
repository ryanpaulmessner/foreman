defmodule Foreman.PromptBoxTest do
  use ExUnit.Case, async: true
  alias Foreman.PromptBox

  @fixtures Path.expand("../fixtures/prompt_boxes", __DIR__)
  defp screen(name), do: File.read!(Path.join(@fixtures, name <> ".txt"))

  test "Claude reads an empty prompt, a short draft and a wrapped 1900-byte draft" do
    for suffix <- ["", "-joined"] do
      assert PromptBox.read("claude", screen("claude-empty" <> suffix)) == {:ok, ""}

      assert PromptBox.read("claude", screen("claude-short-ansi" <> suffix)) ==
               {:ok, "Check the reader, not the sender."}

      assert {:ok, text} = PromptBox.read("claude", screen("claude-long-ansi" <> suffix))
      assert byte_size(screen("long-draft")) == 1900
      assert PromptBox.equal?(text, screen("long-draft"))
    end
  end

  test "Pi reads an empty editor, a short draft and a wrapped 1900-byte draft" do
    for suffix <- ["", "-joined"] do
      assert PromptBox.read("pi", screen("pi-empty" <> suffix)) == {:ok, ""}

      assert PromptBox.read("pi", screen("pi-short" <> suffix)) ==
               {:ok, "Check the reader, not the sender."}

      assert {:ok, text} = PromptBox.read("pi", screen("pi-long" <> suffix))
      assert PromptBox.equal?(text, screen("long-draft"))
    end
  end

  test "Pi reads the box under a labelled Working border, without reading the transcript" do
    for suffix <- ["", "-joined"] do
      assert PromptBox.read("pi", screen("pi-working-empty" <> suffix)) == {:ok, ""}

      assert PromptBox.read("pi", screen("pi-working-draft" <> suffix)) ==
               {:ok, "Check the reader while work continues."}
    end
  end

  test "a labelled Pi border cannot serve as the bottom border" do
    captured =
      "────────────────\nTranscript\n────────────────\ndraft\n── ⠹ Working ────\nfooter\n"

    assert PromptBox.read("pi", captured) == {:error, :cannot_read}
  end

  test "both readers locate the box above five or six footer lines" do
    for harness <- ["claude", "pi"],
        {kind, expected} <- [{"empty", ""}, {"short", "Check the reader, not the sender."}],
        count <- [5, 6] do
      capture_kind = if harness == "claude" and kind == "short", do: "short-ansi", else: kind
      captured = with_footer(screen("#{harness}-#{capture_kind}"), count)
      assert PromptBox.read(harness, captured) == {:ok, expected}
    end

    for count <- [5, 6] do
      assert PromptBox.read("pi", with_footer(screen("pi-working-draft"), count)) ==
               {:ok, "Check the reader while work continues."}
    end
  end

  test "markdown rules in the transcript are never included in the box text" do
    rule = String.duplicate("─", 60)

    for {harness, top, input} <- [
          {"claude", rule, "\e[0m❯ Actual draft"},
          {"pi", rule, "Actual draft"},
          {"pi", "── ⠹ Working " <> String.duplicate("─", 47), "Actual draft"}
        ],
        markdown_rule <- ["---", rule] do
      captured =
        Enum.join(
          [
            rule,
            "Old transcript",
            markdown_rule,
            "Not the draft",
            top,
            input,
            rule,
            "/scratch",
            "model usage",
            "status continued",
            "task one",
            "task two",
            "task three"
          ],
          "\n"
        )

      assert PromptBox.read(harness, captured) == {:ok, "Actual draft"}
    end
  end

  test "a malformed latest box does not fall back to transcript borders" do
    for harness <- ["claude", "pi"] do
      transcript = screen(harness <> "-short") |> String.trim_trailing()
      captured = transcript <> "\n── ⠹ Working ────\nclipped box without a bottom\n"
      assert PromptBox.read(harness, captured) == {:error, :cannot_read}
    end
  end

  test "the bottom border must be in the last twelve non-padding screen rows" do
    for harness <- ["claude", "pi"] do
      assert PromptBox.read(harness, with_footer(screen(harness <> "-empty"), 11)) == {:ok, ""}

      assert PromptBox.read(harness, with_footer(screen(harness <> "-empty"), 12)) ==
               {:error, :cannot_read}
    end
  end

  test "extended footers do not turn dialogs and pickers into input" do
    for {harness, kind} <- [
          {"claude", "question"},
          {"pi", "permission"},
          {"pi", "question"},
          {"pi", "picker"}
        ],
        count <- [5, 6] do
      assert PromptBox.read(harness, with_footer(screen("#{harness}-#{kind}"), count)) ==
               {:error, :cannot_read}
    end
  end

  test "dialogs and collapsed pastes cannot be read as prompt text" do
    for harness <- ["claude", "pi"],
        kind <- ["permission", "question"],
        suffix <- ["", "-joined"] do
      assert PromptBox.read(harness, screen("#{harness}-#{kind}#{suffix}")) ==
               {:error, :cannot_read}
    end

    for suffix <- ["", "-joined"] do
      assert PromptBox.read("claude", screen("claude-collapsed" <> suffix)) ==
               {:error, :cannot_read}
    end
  end

  test "Pi model picker cannot be read as an editor" do
    for suffix <- ["", "-joined"] do
      assert PromptBox.read("pi", screen("pi-picker" <> suffix)) == {:error, :cannot_read}
    end
  end

  test "existing empty-prompt checks keep their answers for every saved screen" do
    for harness <- ["claude", "pi"],
        kind <-
          if(harness == "pi",
            do: [
              "empty",
              "short",
              "long",
              "permission",
              "question",
              "picker",
              "working-empty",
              "working-draft"
            ],
            else: ["empty", "short", "long", "permission", "question"]
          ),
        suffix <- ["", "-joined"] do
      source = %{server: :default, target: "%1", harness: harness}
      captured = screen("#{harness}-#{kind}#{suffix}")

      runner = fn "tmux", args, _ ->
        case Enum.drop(args, 3) do
          ["list-panes" | _] -> {"%1\t@1\tscratch\treader\t1", 0}
          ["display-message" | _] -> {"node\tpi --no-session", 0}
          ["capture-pane" | _] -> {captured, 0}
        end
      end

      expected = if kind == "empty", do: :ok, else: {:error, :prompt_busy}
      assert Foreman.SessionTmux.prompt_ready(source, runner: runner) == expected
    end

    refute Foreman.ChatPrompt.idle?(screen("claude-collapsed"))
    refute Foreman.ChatPrompt.idle?(screen("claude-collapsed-joined"))
  end

  test "missing, clipped and unsupported boxes cannot be read" do
    for harness <- ["claude", "pi"], input <- [nil, "", "$ ", "plain transcript\n"] do
      assert PromptBox.read(harness, input) == {:error, :cannot_read}
    end

    assert PromptBox.read("other", screen("pi-empty")) == {:error, :cannot_read}

    for harness <- ["claude", "pi"] do
      clipped =
        screen(harness <> "-long")
        |> String.split("\n")
        |> Enum.drop_while(&(not String.contains?(&1, "Check item 001")))
        |> Enum.join("\n")

      assert PromptBox.read(harness, clipped) == {:error, :cannot_read}
    end
  end

  test "Claude joins empty continuation rows without losing the draft" do
    multiline =
      String.replace(
        screen("claude-short-ansi"),
        "Check the reader, not the sender.",
        "Check the reader,\n  \n  not the sender."
      )

    assert {:ok, text} = PromptBox.read("claude", multiline)
    assert PromptBox.equal?(text, "Check the reader, not the sender.")
  end

  defp with_footer(captured, count) do
    lines = String.split(captured, "\n")

    bottom =
      lines
      |> Enum.with_index()
      |> Enum.filter(fn {line, _} ->
        Regex.match?(~r/\A─{3,}\z/u, String.replace(line, ~r/\e\[[0-9;]*m/, ""))
      end)
      |> List.last()
      |> elem(1)

    footer = ["/scratch", "model usage", "status continued"] ++ Enum.map(1..count, &"task #{&1}")
    Enum.join(Enum.take(lines, bottom + 1) ++ Enum.take(footer, count), "\n") <> "\n"
  end

  test "comparison joins rows and treats runs of whitespace as one space" do
    assert PromptBox.equal?("Check  the\n next\r\n item", "Check the next item")
    assert PromptBox.equal?(" \n ", "")
    refute PromptBox.equal?("Check the item", "Check another item")
    refute PromptBox.equal?("some thing", "something")
    refute PromptBox.equal?("Yes", "yes")
  end
end
