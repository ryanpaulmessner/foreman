defmodule Foreman.PromptBox.Ansi do
  @moduledoc false

  # tmux -e emits SGR styles, not cursor motion. Keep dim and reverse across rows.
  # Each character is `{grapheme, dim?, reverse?}`. OSC 8 links that end with
  # ESC \ are removed and keep their text; any other escape makes the screen unreadable.
  @osc8 ~r/\e\]8;[^;\e\x00-\x1f\x7f]*;[^\e\x00-\x1f\x7f]*\e\\/

  def decode(screen) do
    tokens =
      @osc8
      |> Regex.replace(screen, "")
      |> then(&Regex.split(~r/(\e\[[0-9;]*m)/, &1, include_captures: true, trim: true))

    with {:ok, chars, styled?} <- decode(tokens, {false, false}, [], false) do
      rows =
        chars
        |> Enum.reverse()
        |> Enum.reduce([[]], fn
          {"\n", _, _}, rows -> [[] | rows]
          char, [row | rest] -> [[char | row] | rest]
        end)
        |> Enum.reverse()
        |> Enum.map(&Enum.reverse/1)

      {:ok, rows, styled?}
    end
  end

  defp decode([], _style, chars, styled?), do: {:ok, chars, styled?}

  defp decode([token | rest], {dim, reverse} = style, chars, styled?) do
    case Regex.run(~r/\A\e\[([0-9;]*)m\z/, token, capture: :all_but_first) do
      [sgr] ->
        codes =
          Enum.map(String.split(sgr, ";"), fn
            "" -> 0
            code -> String.to_integer(code)
          end)

        with {:ok, style} <- style(codes, style), do: decode(rest, style, chars, true)

      _ ->
        if String.contains?(token, "\e") do
          {:error, :cannot_read}
        else
          chars = Enum.reduce(String.graphemes(token), chars, &[{&1, dim, reverse} | &2])
          decode(rest, style, chars, styled?)
        end
    end
  end

  defp style([], style), do: {:ok, style}
  defp style([0 | rest], _style), do: style(rest, {false, false})
  defp style([2 | rest], {_, reverse}), do: style(rest, {true, reverse})
  defp style([22 | rest], {_, reverse}), do: style(rest, {false, reverse})
  defp style([7 | rest], {dim, _}), do: style(rest, {dim, true})
  defp style([27 | rest], {dim, _}), do: style(rest, {dim, false})

  defp style([color, 5, index | rest], style)
       when color in [38, 48, 58] and index in 0..255,
       do: style(rest, style)

  defp style([color, 2, red, green, blue | rest], style)
       when color in [38, 48, 58] and red in 0..255 and green in 0..255 and blue in 0..255,
       do: style(rest, style)

  defp style([code | rest], style)
       when code in [1, 3, 4, 5, 9, 21, 23, 24, 25, 29, 39, 49, 53, 55, 59] or
              code in 30..37 or code in 40..47 or code in 90..97 or code in 100..107,
       do: style(rest, style)

  defp style(_, _), do: {:error, :cannot_read}
end
