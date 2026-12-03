defmodule Foreman.TestPromptBox do
  @moduledoc "A tmux fake's editor: literal keys append, Enter clears, capture redraws."

  def wrap(runner) do
    state = ExUnit.Callbacks.start_supervised!({Agent, fn -> %{} end}, id: make_ref())

    fn command, args, opts ->
      plain = Enum.reject(args, &(&1 == "-e"))
      result = runner.(command, plain, opts)
      pane = args |> Enum.drop_while(&(&1 != "-t")) |> Enum.at(1)

      case result do
        {output, 0} ->
          cond do
            "send-keys" in args and "-l" in args ->
              Agent.update(
                state,
                &Map.update(&1, pane, List.last(args), fn old -> old <> List.last(args) end)
              )

              result

            "send-keys" in args and List.last(args) == "Enter" ->
              Agent.update(state, &Map.delete(&1, pane))
              result

            "capture-pane" in args ->
              draft = Agent.get(state, &Map.get(&1, pane))
              {render(output, draft, "-e" in args), 0}

            true ->
              result
          end

        _ ->
          result
      end
    end
  end

  defp render(screen, nil, false), do: screen

  defp render(screen, nil, true),
    do: if(String.contains?(screen, "───"), do: "\e[0m" <> screen, else: screen)

  defp render(screen, draft, styled?) do
    prefix = if styled?, do: "\e[0m───\n❯ ", else: "───\n"

    footer =
      screen
      |> String.split("\n")
      |> Enum.reverse()
      |> Enum.take_while(&(not String.starts_with?(&1, "───")))
      |> Enum.reverse()
      |> Enum.join("\n")

    prefix <> draft <> "\n───\n" <> footer
  end
end
