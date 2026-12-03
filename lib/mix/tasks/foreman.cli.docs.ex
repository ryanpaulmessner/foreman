defmodule Mix.Tasks.Foreman.Cli.Docs do
  use Mix.Task
  @shortdoc "Generate the CLI command reference in docs/sessions/bb-cli.md"
  @moduledoc "Run `MIX_ENV=test mix foreman.cli.docs`. Does not start the application or contact the board."

  @impl true
  def run([]) do
    Mix.Task.run("compile")
    path = "docs/sessions/bb-cli.md"
    text = File.read!(path)
    reference = Foreman.CLIHelp.reference()
    pattern = ~r/<!-- BEGIN GENERATED CLI HELP -->.*?<!-- END GENERATED CLI HELP -->\n/s

    updated =
      if Regex.match?(pattern, text),
        do: Regex.replace(pattern, text, fn _ -> reference end),
        else: text <> "\n" <> reference

    File.write!(path, updated)
    Mix.shell().info("Generated #{path}")
  end
end
