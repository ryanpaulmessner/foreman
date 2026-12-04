defmodule Foreman.SessionExplain do
  @moduledoc "Read-only stored session evidence with a fresh view of the rule's screen region."
  alias Foreman.{AgentSessions, PaneCapture, SessionStatusRules, SessionTargets}

  @doc """
  Returns `{:ok, explanation}` or `{:error, reason}` for a live registered name.
  Status and evidence come from the stored row, not a new unconfirmed decision.
  `matched_lines` is the current region selected by that rule, not a saved capture.
  This read never applies an observation, creates a card, or writes a receipt.
  """
  def read(name) do
    opts = Application.get_env(:foreman, :session_explain_tmux, [])

    with row when not is_nil(row) <- AgentSessions.live_by_name(name),
         target = PaneCapture.target(row),
         {:ok, panes} <- SessionTargets.list(Keyword.put(opts, :socket, target.socket)),
         {:ok, pane_id} <- SessionTargets.find(panes, target.target),
         pane = Enum.find(panes, &(&1.pane == pane_id)),
         {:ok, screen} <- PaneCapture.read(%{target | target: pane_id}, opts) do
      {status, kind} = status(row.state)

      signal =
        Map.get(
          %{"report" => :report, "rule" => :rule, "screen" => :screen, "title" => :title},
          row.status_signal,
          :activity
        )

      result = %{
        status: status,
        kind: kind,
        signal: signal,
        rule_id: row.status_rule,
        matched_lines: SessionStatusRules.read_region(screen, row.status_rule)
      }

      {:ok, decorate(result, Map.get(pane, :title, ""))}
    else
      nil -> {:error, :unknown_session}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "The fields shared by live and saved-screen explanations."
  def decorate(result, title), do: Map.merge(result, %{title: title, signal_order: order(result)})

  defp status("waiting.permission"), do: {:waiting, :permission}
  defp status("waiting.question"), do: {:waiting, :question}
  defp status("waiting.usage_limit"), do: {:waiting, :usage_limit}
  defp status("idle"), do: {:idle, nil}
  defp status(_), do: {:working, nil}

  defp order(%{signal: :report}), do: 1
  defp order(%{signal: :title}), do: 2
  defp order(%{signal: :rule, status: :working}), do: 2
  defp order(%{signal: :rule}), do: 3
  defp order(%{signal: :screen}), do: 4
  defp order(%{signal: :activity}), do: 5
end
