defmodule Foreman.SessionExplainCLI do
  @moduledoc "Read-only explanations of live sessions and saved screens."
  @switches [file: :string, title: :string, harness: :string, command: :string, json: :boolean]
  @usage "usage: foreman session explain <name> [--json] | --file <screen.txt> --title <title> --harness claude|pi [--command <command>] [--json]"

  def run(args, transport \\ []) do
    {opts, rest, invalid} = OptionParser.parse(args, strict: @switches)

    case {rest, invalid, Keyword.drop(opts, [:json])} do
      {[name], [], []} -> live(name, opts, transport)
      _ -> offline(opts, rest, invalid)
    end
  end

  defp live(name, opts, transport) do
    {code, body} =
      Foreman.CLITransport.deliver(%{"action" => "session_explain", "name" => name}, transport)

    cond do
      opts[:json] ->
        IO.puts(Jason.encode!(body))

      body["warning"] ->
        IO.puts(:stderr, body["warning"])

      true ->
        IO.puts(
          format(%{
            status: body["status"],
            kind: body["kind"],
            signal: body["signal"],
            signal_order: body["signal_order"],
            rule_id: body["rule_id"],
            title: body["title"],
            matched_lines: body["matched_lines"]
          })
        )
    end

    code
  end

  defp offline(opts, rest, invalid) do
    with {[], []} <- {rest, invalid},
         file when is_binary(file) <- opts[:file],
         title when is_binary(title) <- opts[:title],
         harness when harness in ["claude", "pi"] <- opts[:harness],
         {:ok, screen} <- File.read(file),
         true <- String.valid?(screen) do
      result =
        Foreman.SessionStatus.decide(%{
          harness: harness,
          title: title,
          command: opts[:command] || harness,
          screen: screen,
          report: nil,
          activity: %{mark: nil, at: 0},
          now: 0
        })

      result = Foreman.SessionExplain.decorate(result, title)
      IO.puts(if opts[:json], do: Jason.encode!(result), else: format(result))
      0
    else
      false -> error(opts, "Screen must be UTF-8 text")
      {:error, reason} -> error(opts, "Cannot read screen: #{:file.format_error(reason)}")
      _ -> error(opts, @usage)
    end
  end

  defp format(result) do
    [
      "Status: #{result.status}",
      "Kind: #{result.kind || "none"}",
      "Signal: #{result.signal_order} (#{result.signal})",
      "Rule: #{result.rule_id || "none"}",
      "Title: #{result.title}",
      "Matched lines:" | result.matched_lines
    ]
    |> Enum.join("\n")
  end

  defp error(opts, message) do
    if opts[:json], do: IO.puts(Jason.encode!(%{error: message})), else: IO.puts(:stderr, message)
    1
  end
end
