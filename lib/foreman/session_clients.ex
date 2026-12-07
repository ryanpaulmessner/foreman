defmodule Foreman.SessionClients do
  @moduledoc "One client listing per tmux server, with each client's current pane and focus capability."

  def list(socket, opts \\ []) do
    runner = Keyword.get(opts, :runner, &System.cmd/3)

    format =
      Enum.join(
        [
          ~S(#{client_name}),
          ~S(#{pane_id}),
          ~S(#{client_flags}),
          ~S(#{focus-events}),
          ~S(#{client_activity})
        ],
        "\t"
      )

    case runner.("tmux", ["-N", "-L", socket, "list-clients", "-F", format],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        parse(output)

      {output, _} ->
        if String.starts_with?(output, "no server running on ") or
             (String.starts_with?(output, "error connecting to ") and
                String.contains?(output, "No such file or directory")),
           do: {:ok, []},
           else: {:error, :tmux_unavailable}
    end
  rescue
    ErlangError -> {:error, :tmux_unavailable}
  end

  defp parse(output) do
    Enum.reduce_while(String.split(output, "\n", trim: true), {:ok, []}, fn line,
                                                                            {:ok, clients} ->
      with [id, pane, flags, focus_events, activity] <- String.split(line, "\t"),
           true <- id != "" and Regex.match?(~r/\A%\d+\z/, pane),
           {activity, ""} <- Integer.parse(activity) do
        focused = if focus_events == "1", do: "focused" in String.split(flags, ","), else: nil
        {:cont, {:ok, [%{id: id, pane: pane, focused: focused, activity: activity} | clients]}}
      else
        _ -> {:halt, {:error, :tmux_unavailable}}
      end
    end)
  end
end
