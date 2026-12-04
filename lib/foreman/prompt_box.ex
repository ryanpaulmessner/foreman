defmodule Foreman.PromptBox do
  @moduledoc """
  Pure readers for Claude Code and Pi prompt boxes. Returns `{:ok, text}`,
  including `{:ok, ""}` for an empty box, or `{:error, :cannot_read}`.
  Rendered rows are joined with spaces; use `equal?/2` for comparison.

  Claude requires `capture-pane -p -e` (optionally `-J`) to distinguish typed
  text from dim prompt suggestions. Wholly dim input is empty. Claude 2.1.336 may
  draw its cursor as a reverse-video first letter of a suggestion; that box is
  also empty when every other visible letter is dim. Mixed typed and
  dim text is refused: Enter might accept the completion as well as the draft.
  OSC 8 links that end with ESC \\ are read as their link text.
  Plain Claude captures are accepted only
  when the visible box is empty; any visible text without SGR styles is refused.
  Unsupported terminal escapes or SGR styles are also refused.

  Pi uses plain `capture-pane -p` (optionally `-J`), without `-e`.

  Both borders and the whole editor must be visible. The newest border in the
  last twelve screen rows (after trailing blank padding) must be a plain bottom
  rule; there is no fallback to older transcript borders. Pi's top rule may carry
  a working-status label. Claude's first input row must start with its prompt glyph.
  Dialogs, pickers and collapsed Claude pastes are not readable.
  Layout evidence: `test/fixtures/prompt_boxes/README.md`.

  This reads text, not session readiness. Callers must still check lifecycle
  state before typing or pressing Enter. Empty here means no typed draft, not
  that Enter has no effect: Enter on a Claude suggestion can submit it.
  Existing empty-prompt checks are unchanged. A screen read and a later key
  are not atomic.
  """

  @doc "Compare text after trimming and joining whitespace-separated words. Case is preserved."
  def equal?(left, right) when is_binary(left) and is_binary(right),
    do: words(left) == words(right)

  @doc "Read the visible box: `{:ok, text}` (empty is `\"\"`) or `{:error, :cannot_read}`."
  def read("claude", screen) when is_binary(screen) do
    with {:ok, styled_rows, styled?} <- Foreman.PromptBox.Ansi.decode(screen),
         plain = Enum.map_join(styled_rows, "\n", &characters/1),
         {:ok, [{first, index} | rest] = box} <- box_rows(plain, "claude"),
         [_, prefix] <- Regex.run(~r/\A([❯>]\s?)/u, first),
         true <- Enum.all?(rest, fn {row, _} -> row == "" or String.starts_with?(row, "  ") end),
         false <- Enum.any?(box, fn {row, _} -> String.contains?(row, "[Pasted text #") end) do
      first = styled_rows |> Enum.at(index) |> Enum.drop(String.length(prefix))

      remaining =
        Enum.flat_map(rest, fn {_, index} ->
          [{" ", false, false} | Enum.drop(Enum.at(styled_rows, index), 2)]
        end)

      typed_characters(first ++ remaining, styled?)
    else
      _ -> {:error, :cannot_read}
    end
  end

  def read("pi", screen) when is_binary(screen) do
    with {:ok, rows} <- box_rows(screen, "pi"),
         false <-
           Enum.any?(rows, fn {row, _} ->
             Regex.match?(~r/escape\/ctrl\+c (?:to )?cancel/i, row)
           end) do
      {:ok, rows |> Enum.map_join(" ", &elem(&1, 0)) |> String.trim()}
    else
      _ -> {:error, :cannot_read}
    end
  end

  def read(_, _), do: {:error, :cannot_read}

  defp box_rows(screen, harness) do
    lines =
      screen
      |> String.split("\n")
      |> Enum.map(&String.trim_trailing/1)
      |> Enum.with_index()
      |> Enum.reverse()

    lines = Enum.drop_while(lines, fn {row, _} -> row == "" end)

    with index when is_integer(index) <-
           lines
           |> Enum.take(12)
           |> Enum.find_index(fn {row, _} -> rule?(row) or labelled_rule?(row) end),
         [{bottom, _} | rest] <- Enum.drop(lines, index),
         true <- rule?(bottom),
         {input, [_top | _]} when input != [] <-
           Enum.split_while(rest, fn {row, _} -> not top_rule?(row, harness) end) do
      {:ok, Enum.reverse(input)}
    else
      _ -> {:error, :cannot_read}
    end
  end

  defp characters(chars), do: Enum.map_join(chars, &elem(&1, 0))

  defp typed_characters(chars, false) do
    if String.trim(characters(chars)) == "", do: {:ok, ""}, else: {:error, :cannot_read}
  end

  # Claude 2.1.336 draws the cursor on a suggestion as a reverse-video first
  # letter (fixtures claude-startup-link-ansi-joined, claude-next-suggestion-cursor-ansi).
  defp typed_characters([{first, false, true} | rest] = chars, true) do
    if not blank?(first) and cursor_on_suggestion?(rest),
      do: {:ok, ""},
      else: typed_or_suggestion(chars)
  end

  defp typed_characters(chars, true), do: typed_or_suggestion(chars)

  defp cursor_on_suggestion?(rest) do
    letters = Enum.reject(rest, fn {char, _, _} -> blank?(char) end)
    letters != [] and Enum.all?(letters, &match?({_, true, false}, &1))
  end

  defp blank?(char), do: String.trim(char) == ""

  defp typed_or_suggestion(chars) do
    result =
      Enum.reduce_while(chars, {[], nil}, fn {char, dim?, _reverse?}, {text, kind} ->
        char_kind = if dim?, do: :suggestion, else: :typed

        cond do
          blank?(char) -> {:cont, {[char | text], kind}}
          kind != nil and kind != char_kind -> {:halt, {:error, :cannot_read}}
          dim? -> {:cont, {text, :suggestion}}
          true -> {:cont, {[char | text], :typed}}
        end
      end)

    case result do
      {:error, _} = error -> error
      {text, _} -> {:ok, text |> Enum.reverse() |> Enum.join() |> String.trim()}
    end
  end

  defp top_rule?(line, "pi"), do: rule?(line) or labelled_rule?(line)
  defp top_rule?(line, "claude"), do: rule?(line)

  defp labelled_rule?(line), do: Regex.match?(~r/\A─{2,} \S.* ─{3,}\z/u, line)
  defp rule?(line), do: Regex.match?(~r/\A─{3,}\z/u, line)

  defp words(text), do: String.split(text)
end
