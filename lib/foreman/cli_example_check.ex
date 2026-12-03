defmodule Foreman.CLIExampleCheck do
  @moduledoc "Checks command and flag names in Markdown examples, without executing them."
  alias Foreman.CLIHelp

  def check(files) do
    Enum.flat_map(files, fn file ->
      case File.read(file) do
        {:ok, text} ->
          text
          |> examples()
          |> Enum.flat_map(fn {line, example} ->
            example |> commands(line) |> Enum.flat_map(&validate(file, &1))
          end)

        {:error, reason} ->
          ["#{file}:1: cannot read file: #{:file.format_error(reason)}"]
      end
    end)
  end

  # Fences are consumed before inline spans, so their backticks cannot be read twice.
  defp examples(text) do
    pattern =
      ~r/^[ \t]*(`{3,}|~{3,})[^\n]*\n.*?^[ \t]*\1[ \t]*$|(`+)([^`]|(?!\2)`)*?\2|^(?: {4}|\t)[^\n]*(?:\n(?: {4}|\t)[^\n]*)*/ms

    Regex.scan(pattern, text, return: :index, capture: :first)
    |> Enum.map(fn [{start, length}] ->
      chunk = binary_part(text, start, length)
      line = line_at(text, start)

      if Regex.match?(~r/\A[ \t]*(`{3,}|~{3,})/, chunk) do
        [_opening | body] = String.split(chunk, "\n")
        {line + 1, body |> Enum.drop(-1) |> Enum.join("\n")}
      else
        {line, String.trim(chunk, "`")}
      end
    end)
  end

  defp line_at(text, index),
    do: text |> binary_part(0, index) |> String.split("\n") |> length()

  defp commands(text, start_line) do
    # Quotes and angle-bracket placeholders are single values, never flag sources.
    pattern =
      ~r/\\\n|(?<!\S)\#[^\n]*|\$?'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|<[^>\n]+>|[\n;|&()]|[^\s;|&()'"<>]+/u

    tokens =
      Regex.scan(pattern, text, return: :index, capture: :first)
      |> Enum.map(fn [{offset, size}] ->
        {binary_part(text, offset, size), start_line + line_at(text, offset) - 1}
      end)
      |> Enum.reject(fn {token, _} -> token == "\\\n" or String.starts_with?(token, "#") end)

    tokens
    |> Enum.chunk_by(fn {token, _} -> token in ["\n", ";", "|", "&", "(", ")"] end)
    |> Enum.flat_map(fn chunk ->
      {prefix, rest} =
        Enum.split_while(chunk, fn {token, _} -> token not in ["foreman", "./foreman"] end)

      case {command_prefix?(prefix), rest} do
        {true, [_foreman | args]} -> [args]
        _ -> []
      end
    end)
  end

  defp command_prefix?([]), do: true
  defp command_prefix?([{"$", _} | rest]), do: command_prefix?(rest)

  defp command_prefix?([{token, _} | rest]) do
    if Regex.match?(~r/^[A-Za-z_][A-Za-z0-9_]*=/, token) do
      rest =
        case rest do
          [{value, _} | tail] ->
            if String.ends_with?(token, "=") and
                 String.starts_with?(value, ["\"", "'", "$'", "<"]),
               do: tail,
               else: rest

          [] ->
            []
        end

      command_prefix?(rest)
    else
      false
    end
  end

  defp validate(file, [{"help", _}, {target, _} | _] = tokens) do
    if String.starts_with?(target, "-"),
      do: validate_command(file, tokens),
      else: validate(file, tl(tokens))
  end

  defp validate(file, tokens), do: validate_command(file, tokens)

  defp validate_command(_file, []), do: []

  defp validate_command(file, [{verb, line} | rest]) do
    table = CLIHelp.commands()

    second =
      case rest do
        [{value, _} | _] -> value
        [] -> ""
      end

    name =
      if Enum.any?(table, &(elem(&1, 0) == verb <> " " <> second)),
        do: verb <> " " <> second,
        else: verb

    command = Enum.find(table, &(elem(&1, 0) == name))

    cond do
      placeholder?(verb) ->
        []

      is_nil(command) ->
        ["#{file}:#{line}: unknown command: #{verb}"]

      verb in ["session", "epic", "dep", "doc"] and name == verb and second != "" and
        not placeholder?(second) and not String.starts_with?(second, "-") ->
        ["#{file}:#{line}: unknown command: #{verb} #{second}"]

      true ->
        validate_flags(file, name, rest, CLIHelp.command_flags(command))
    end
  end

  defp validate_flags(file, name, tokens, flags) do
    known = Map.new(flags, fn {flag, type, _} -> {flag, type} end)

    tokens
    |> Enum.reduce_while([], fn {raw, line}, problems ->
      token = String.trim_leading(raw, "[") |> String.trim_trailing("]")
      flag = token |> String.split("=", parts: 2) |> hd() |> String.trim_leading("--")
      negative = String.replace_prefix(flag, "no-", "")

      cond do
        token == "--" ->
          {:halt, problems}

        not String.starts_with?(token, "-") or Regex.match?(~r/^-\d+(\.\d+)?$/, token) ->
          {:cont, problems}

        Map.has_key?(known, flag) ->
          {:cont, problems}

        String.starts_with?(flag, "no-") and known[negative] == "boolean" ->
          {:cont, problems}

        true ->
          {:cont,
           problems ++
             [
               "#{file}:#{line}: unknown flag for #{name}: #{token |> String.split("=", parts: 2) |> hd()}"
             ]}
      end
    end)
  end

  defp placeholder?(value),
    do: String.starts_with?(value, ["<", "$", "…", "...", "["]) or value == "[options]"
end
