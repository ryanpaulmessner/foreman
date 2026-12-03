defmodule Foreman.SessionExplainCLI do
  @moduledoc "Offline explanation of a saved session screen."
  @switches [file: :string, title: :string, harness: :string, command: :string, json: :boolean]
  @usage "usage: foreman session explain --file <screen.txt> --title <title> --harness claude|pi [--command <command>] [--json]"

  def run(args) do
    {opts, rest, invalid} = OptionParser.parse(args, strict: @switches)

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

      result = Map.merge(result, %{title: title, signal_order: order(result)})
      IO.puts(if opts[:json], do: Jason.encode!(result), else: format(result))
      0
    else
      false -> error(opts, "Screen must be UTF-8 text")
      {:error, reason} -> error(opts, "Cannot read screen: #{:file.format_error(reason)}")
      _ -> error(opts, @usage)
    end
  end

  defp order(%{signal: :report}), do: 1
  defp order(%{signal: :title, status: :working}), do: 2
  defp order(%{signal: :rule, status: :working}), do: 2
  defp order(%{signal: :rule}), do: 3
  defp order(%{signal: :screen}), do: 4
  defp order(%{signal: :activity}), do: 5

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
