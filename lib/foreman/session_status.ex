defmodule Foreman.SessionStatus do
  @moduledoc """
  Pure, single-read session status decision. It does not change the lifecycle.

  Times are seconds on the same clock, supplied by the caller. `activity.at` is
  when `activity.mark` last changed; the caller compares marks. `screen_changed_at`
  defaults to that time. `report` is nil or the last accepted report, including
  its state, kind, sequence counter and time. Report counters are accepted or
  rejected at ingestion, not here.

  A report must be newer than both screen-change times. This returns the next
  candidate when a report is stale; the monitor must confirm a conflicting
  screen answer twice before replacing the report (spec decision 1). The monitor
  also owns two-read idle confirmation. Neither history is stored here.
  """

  @type status :: :working | :idle | :waiting
  @type kind :: :permission | :question | :usage_limit | nil
  @type result :: %{
          status: status(),
          kind: kind(),
          signal: :report | :title | :rule | :screen | :activity,
          rule_id: String.t() | nil,
          matched_lines: [String.t()]
        }
  @type input :: %{
          required(:harness) => String.t() | nil,
          required(:title) => String.t(),
          required(:command) => String.t(),
          required(:screen) => String.t(),
          required(:report) =>
            nil | %{state: status(), kind: kind(), seq: non_neg_integer(), at: number()},
          required(:activity) => %{mark: term(), at: number()},
          required(:now) => number(),
          optional(:screen_changed_at) => number()
        }
  @shells ~w(sh bash zsh fish dash ksh tcsh csh nu pwsh powershell ash)

  @spec decide(input()) :: result()
  def decide(input) do
    claude? = input.harness == "claude" and not shell?(input.command)

    cond do
      fresh_report?(input) ->
        %{result(input.report.state, :report) | kind: input.report.kind}

      claude? and Regex.match?(~r/\A[\x{2800}-\x{28FF}◐◑◒◓] /u, input.title) ->
        result(:working, :title)

      claude? ->
        Foreman.SessionStatusRules.match(input.screen) ||
          if(Foreman.SessionStatusRules.prompt_box?(input.screen),
            do: result(:idle, :screen),
            else: activity(input)
          )

      true ->
        activity(input)
    end
  end

  defp fresh_report?(%{harness: harness, report: %{at: at}} = input)
       when harness in ["claude", "pi"] do
    at > max(input.activity.at, Map.get(input, :screen_changed_at, input.activity.at))
  end

  defp fresh_report?(_input), do: false

  defp activity(input) do
    status = if input.now - input.activity.at >= 120, do: :idle, else: :working
    result(status, :activity)
  end

  defp shell?(command),
    do: command |> Path.basename() |> String.trim_leading("-") |> then(&(&1 in @shells))

  defp result(status, signal),
    do: %{status: status, kind: nil, signal: signal, rule_id: nil, matched_lines: []}
end
