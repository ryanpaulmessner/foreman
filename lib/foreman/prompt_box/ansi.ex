defmodule Foreman.PromptBox.Ansi do
  @moduledoc false

  # tmux -e emits SGR styles, not cursor motion. Keep the dim attribute across rows.
  def decode(screen) do
    tokens = Regex.split(~r/(\e\[[0-9;]*m)/, screen, include_captures: true, trim: true)

    with {:ok, chars, styled?} <- decode(tokens, false, [], false) do
      rows =
        chars
        |> Enum.reverse()
        |> Enum.reduce([[]], fn
          {"\n", _}, rows -> [[] | rows]
          char, [row | rest] -> [[char | row] | rest]
        end)
        |> Enum.reverse()
        |> Enum.map(&Enum.reverse/1)

      {:ok, rows, styled?}
    end
  end

  defp decode([], _dim, chars, styled?), do: {:ok, chars, styled?}

  defp decode([token | rest], dim, chars, styled?) do
    case Regex.run(~r/\A\e\[([0-9;]*)m\z/, token, capture: :all_but_first) do
      [sgr] ->
        codes =
          Enum.map(String.split(sgr, ";"), fn
            "" -> 0
            code -> String.to_integer(code)
          end)

        with {:ok, dim} <- dim(codes, dim), do: decode(rest, dim, chars, true)

      _ ->
        if String.contains?(token, "\e") do
          {:error, :cannot_read}
        else
          chars = Enum.reduce(String.graphemes(token), chars, &[{&1, dim} | &2])
          decode(rest, dim, chars, styled?)
        end
    end
  end

  defp dim([], dim), do: {:ok, dim}
  defp dim([0 | rest], _dim), do: dim(rest, false)
  defp dim([2 | rest], _dim), do: dim(rest, true)
  defp dim([22 | rest], _dim), do: dim(rest, false)

  defp dim([color, 5, index | rest], dim)
       when color in [38, 48, 58] and index in 0..255,
       do: dim(rest, dim)

  defp dim([color, 2, red, green, blue | rest], dim)
       when color in [38, 48, 58] and red in 0..255 and green in 0..255 and blue in 0..255,
       do: dim(rest, dim)

  defp dim([code | rest], dim)
       when code in [1, 3, 4, 5, 7, 9, 21, 23, 24, 25, 27, 29, 39, 49, 53, 55, 59] or
              code in 30..37 or code in 40..47 or code in 90..97 or code in 100..107,
       do: dim(rest, dim)

  defp dim(_, _), do: {:error, :cannot_read}
end
