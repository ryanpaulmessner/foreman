defmodule Foreman.PromptBoxAnsiTest do
  use ExUnit.Case, async: true
  alias Foreman.PromptBox

  @fixtures Path.expand("../fixtures/prompt_boxes", __DIR__)
  defp screen(name), do: File.read!(Path.join(@fixtures, name <> ".txt"))

  test "Claude's real dim suggestion and startup placeholder are empty input" do
    for name <- [
          "claude-suggestion-ansi",
          "claude-suggestion-ansi-joined",
          "claude-placeholder-ansi",
          "claude-empty-ansi"
        ] do
      assert PromptBox.read("claude", screen(name)) == {:ok, ""}
    end
  end

  test "Claude's styled typed drafts remain text, including the 1900-byte draft" do
    for suffix <- ["", "-joined"] do
      assert PromptBox.read("claude", screen("claude-short-ansi" <> suffix)) ==
               {:ok, "Check the reader, not the sender."}

      assert {:ok, text} = PromptBox.read("claude", screen("claude-long-ansi" <> suffix))
      assert PromptBox.equal?(text, screen("long-draft"))
    end

    assert PromptBox.read("claude", screen("claude-suggestion-prefix-ansi")) == {:ok, "go ahead"}
  end

  test "Claude 2.1.336 suggestions with the cursor drawn on the first letter are empty input" do
    for name <- [
          "claude-startup-link-ansi-joined",
          "claude-startup-cursor-ansi",
          "claude-startup-cursor-ansi-joined",
          "claude-suggestion-cursor-ansi",
          "claude-suggestion-cursor-ansi-joined",
          "claude-next-suggestion-cursor-ansi",
          "claude-next-suggestion-cursor-ansi-joined",
          "claude-cursor-empty-ansi",
          "claude-cursor-empty-ansi-joined",
          "claude-native-suggestion-ansi"
        ] do
      assert PromptBox.read("claude", screen(name)) == {:ok, ""}, name
    end
  end

  test "Claude 2.1.336 typed text with the cursor at the start, middle or end stays typed text" do
    for place <- ["start", "middle", "end"], suffix <- ["", "-joined"] do
      name = "claude-typed-cursor-#{place}-ansi#{suffix}"
      assert PromptBox.read("claude", screen(name)) == {:ok, "Check the cursor reader."}, name
    end

    assert PromptBox.read("claude", screen("claude-native-prefix-ansi")) == {:ok, "b"}

    for name <- [
          "claude-suggestion-cursor-prefix-ansi",
          "claude-suggestion-cursor-prefix-home-ansi"
        ],
        suffix <- ["", "-joined"] do
      assert PromptBox.read("claude", screen(name <> suffix)) == {:ok, "w"}, name <> suffix
    end
  end

  test "a cursor on the first letter is a suggestion only when every other letter is dim" do
    assert PromptBox.read("claude", styled_box("❯ \e[7mT\e[0;2mry it\e[0m")) == {:ok, ""}
    assert PromptBox.read("claude", styled_box("❯ \e[7mT\e[0;2mry\n  \e[2mit\e[0m")) == {:ok, ""}
    assert PromptBox.read("claude", styled_box("❯ \e[7mT\e[0mry it")) == {:ok, "Try it"}
    assert PromptBox.read("claude", styled_box("❯ \e[7mT\e[0m")) == {:ok, "T"}

    for input <- [
          "❯ \e[7mT\e[0;2mry\e[0m it",
          "❯ \e[7mT\e[0mry \e[2mit\e[0m",
          "❯ \e[7mT\e[0;2mry \e[0;7mi\e[0;2mt\e[0m",
          "❯ a\e[7mT\e[0;2mry\e[0m",
          "❯ \e[7mTr\e[0;2my\e[0m"
        ] do
      assert PromptBox.read("claude", styled_box(input)) == {:error, :cannot_read}, input
    end
  end

  test "OSC 8 links are stripped and keep their text; other escapes are still refused" do
    link = "\e]8;id=a1;https://example.com/docs\e\\https://example.com/docs\e]8;;\e\\"
    rule = String.duplicate("─", 60)

    assert PromptBox.read("claude", "notice #{link}\n" <> styled_box("❯ \e[2mTry it\e[0m")) ==
             {:ok, ""}

    assert PromptBox.read("claude", "#{rule}\n\e[39m❯ see #{link}\n#{rule}\n") ==
             {:ok, "see https://example.com/docs"}

    for prefix <- [
          "\e]8;;https://example.com\ahttps://example.com\e]8;;\a",
          "\e]0;title\e\\",
          "\e]8;;https://example.com",
          "\e]8;;https://exa\e[2mmple.com\e\\",
          "\eP1$r\e\\"
        ] do
      assert PromptBox.read("claude", prefix <> "\n" <> styled_box("❯ \e[2mTry it\e[0m")) ==
               {:error, :cannot_read},
             inspect(prefix)
    end
  end

  test "plain Claude captures cannot distinguish a suggestion from a typed draft" do
    for name <- [
          "claude-suggestion-plain",
          "claude-short",
          "claude-short-joined",
          "claude-long",
          "claude-long-joined"
        ] do
      assert PromptBox.read("claude", screen(name)) == {:error, :cannot_read}
    end

    assert PromptBox.read("claude", screen("claude-empty")) == {:ok, ""}
  end

  test "a styled permission dialog is not a prompt" do
    assert PromptBox.read("claude", screen("claude-permission-ansi")) == {:error, :cannot_read}
  end

  test "the unchanged empty checks refuse suggestions in both plain and styled captures" do
    for name <- [
          "claude-suggestion-plain",
          "claude-suggestion-ansi",
          "claude-suggestion-ansi-joined",
          "claude-placeholder-ansi",
          "claude-empty-ansi",
          "claude-short-ansi",
          "claude-short-ansi-joined",
          "claude-long-ansi",
          "claude-long-ansi-joined",
          "claude-permission-ansi",
          "claude-suggestion-prefix-ansi"
        ] do
      captured = screen(name)
      refute Foreman.ChatPrompt.idle?(captured)

      runner = fn "tmux", args, _ ->
        case Enum.drop(args, 3) do
          ["list-panes" | _] -> {"%1\t@1\tscratch\treader\t1", 0}
          ["capture-pane" | _] -> {captured, 0}
        end
      end

      assert Foreman.SessionTmux.prompt_ready(
               %{server: :default, target: "%1", harness: "claude"},
               runner: runner
             ) ==
               {:error, :prompt_busy}
    end
  end

  test "a typed draft with a dim completion is refused because Enter semantics are unknown" do
    captured = styled_box("\e[39m❯ go ahead\e[2m and build it\e[0m")
    assert PromptBox.read("claude", captured) == {:error, :cannot_read}
  end

  test "dim state carries across wrapped rows and reset ends it" do
    assert PromptBox.read("claude", styled_box("❯ \e[2mgo ahead\n  and build it\e[0m")) ==
             {:ok, ""}

    assert PromptBox.read("claude", styled_box("\e[2m❯ \e[22mtyped draft")) ==
             {:ok, "typed draft"}

    assert PromptBox.read("claude", styled_box("\e[2m❯ \e[0mtyped draft")) == {:ok, "typed draft"}
  end

  test "colour channel 2 is not the dim attribute" do
    assert PromptBox.read("claude", styled_box("❯ \e[38;2;2;100;200mtyped draft")) ==
             {:ok, "typed draft"}

    assert PromptBox.read("claude", styled_box("❯ \e[38;5;2mtyped draft")) == {:ok, "typed draft"}
  end

  test "non-dim text after ghost text is ambiguous and refused" do
    assert PromptBox.read("claude", styled_box("❯ \e[2mghost\e[22m typed")) ==
             {:error, :cannot_read}
  end

  test "opaque paste markers and unsupported terminal sequences are refused" do
    for input <- [
          "❯ draft\e[2K",
          "\e[2K❯ draft",
          "❯ \e[38;2mtext",
          "❯ \e[8mhidden",
          "❯ \e[38:2:1:2:3mtext",
          "❯ [Pasted text #1]",
          "❯ \e[2m[Pasted text #1]\e[0m"
        ] do
      assert PromptBox.read("claude", styled_box(input)) == {:error, :cannot_read}
    end
  end

  defp styled_box(input) do
    rule = String.duplicate("─", 60)
    "\e[38;5;244m#{rule}\n\e[39m#{input}\n\e[0m#{rule}\nfooter\n"
  end
end
