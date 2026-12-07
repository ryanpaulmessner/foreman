defmodule Foreman.TypingCallSitesTest do
  use ExUnit.Case, async: true

  test "only the guarded typer and locked Reply/option transport contain send-keys" do
    sites =
      for path <- Path.wildcard("lib/**/*.ex"),
          ast = path |> File.read!() |> Code.string_to_quoted!(),
          {name, body} <- definitions(ast),
          contains_send_keys?(body),
          do: {path, name}

    assert Enum.sort(Enum.uniq(sites)) == [
             {"lib/foreman/pane_typer.ex", :type_checked},
             {"lib/foreman/pane_typer.ex", :type_chunks},
             {"lib/foreman/session_tmux.ex", :send_key},
             {"lib/foreman/session_tmux.ex", :type_keys}
           ]
  end

  defp definitions(ast) do
    {_, definitions} =
      Macro.prewalk(ast, [], fn
        {kind, _, [{name, _, _}, body]} = node, acc when kind in [:def, :defp] ->
          {node, [{name, body} | acc]}

        node, acc ->
          {node, acc}
      end)

    definitions
  end

  defp contains_send_keys?(ast) do
    {_, found} =
      Macro.prewalk(ast, false, fn node, found -> {node, found or node == "send-keys"} end)

    found
  end
end
