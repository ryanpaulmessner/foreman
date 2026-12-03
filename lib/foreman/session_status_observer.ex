defmodule Foreman.SessionStatusObserver do
  @moduledoc "Monitor-owned screen cache and confirmation history. No history is written per tick."
  alias Foreman.{AgentSessions, PaneCapture, SessionStatus, SessionStatusConfirmation}

  def observe(row, pane, history, opts) do
    now = Keyword.get(opts, :now) || DateTime.utc_now()
    key = {row.id, row.tmux_server, row.pane_id, row.started_at}
    previous = Map.get(history, key, %{})
    mark = AgentSessions.pane_mark(pane)
    title = Map.get(pane, :title, "")
    command = Map.get(pane, :command, "")
    activity = activity(previous, row, mark, now)

    input = %{
      harness: row.harness,
      title: title,
      command: command,
      screen: "",
      report: nil,
      activity: %{mark: mark, at: seconds(activity.at)},
      now: seconds(now)
    }

    candidate = SessionStatus.decide(input)
    capture_key = mark

    previous =
      Map.put_new_lazy(previous, :saved_capture, fn -> Foreman.SessionCaptures.get(row.id) end)

    with {:ok, screen, read_at, screen_mark} <-
           screen(row, pane, input, candidate, previous, capture_key, now, opts) do
      report = report(row)

      report =
        if report && previous[:report_identity] == {report.seq, report.at} &&
             previous[:report_confirmation] == :confirmed,
           do: nil,
           else: report

      screen_changed_at =
        if previous[:screen] == screen,
          do: Map.get(previous, :screen_changed_at, activity.at),
          else: now

      candidate =
        SessionStatus.decide(
          Map.merge(input, %{
            screen: screen,
            report: report,
            screen_changed_at: seconds(screen_changed_at)
          })
        )

      current = Map.merge(previous, %{activity: activity, screen_changed_at: screen_changed_at})

      current =
        Map.merge(current, %{capture_key: screen_mark, screen: screen, screen_at: read_at})

      {idle, _} =
        SessionStatusConfirmation.step(
          Map.get(previous, :idle, :empty),
          if(candidate.status == :idle, do: :match, else: :reset),
          %{}
        )

      waiting_kind =
        case row.state do
          "waiting.permission" -> :permission
          "waiting.question" -> :question
          _ -> nil
        end

      absent? =
        not is_nil(waiting_kind) and
          not (candidate.status == :waiting and candidate.kind == waiting_kind)

      {absent, _} =
        SessionStatusConfirmation.step(
          Map.get(previous, :absent, :empty),
          if(absent?, do: :match, else: :reset),
          %{}
        )

      {candidate, current} = confirm_report(candidate, report, current)
      current = Map.merge(current, %{idle: idle, absent: absent, decision: candidate.status})

      clear =
        case {waiting_kind, absent} do
          {:permission, :confirmed} -> [:prompt_cleared]
          {:question, :confirmed} -> [:last_card_closed]
          _ -> []
        end

      events =
        cond do
          absent? and absent != :confirmed ->
            []

          candidate.status == :working ->
            clear ++ [:output_changed]

          candidate.status == :waiting ->
            clear ++ [waiting_event(candidate.kind)]

          idle == :confirmed or candidate.signal == :activity ->
            start = if row.state == "starting", do: [:output_changed], else: []
            clear ++ start ++ [:quiet]

          true ->
            clear
        end

      rule_absence =
        for card <- Foreman.SessionWaiting.rule_cards(row.id), into: %{} do
          matches? = Foreman.SessionWaiting.rule_matches?(card, candidate)
          prior = get_in(previous, [:rule_absence, card.id]) || :empty

          {confirmation, _} =
            SessionStatusConfirmation.step(prior, if(matches?, do: :reset, else: :match), %{})

          {card.id, confirmation}
        end

      cleared = for {id, :confirmed} <- rule_absence, do: id

      if events != [] or cleared != [] do
        seen? = seen?(row, previous, opts, now)

        AgentSessions.observe_status(row, candidate, events, activity, now, pane, cleared,
          seen?: seen?
        )
      end

      Map.put(history, key, Map.put(current, :rule_absence, rule_absence))
    else
      {:error, _} -> Map.put(history, key, previous)
    end
  end

  defp seen?(row, previous, opts, now) do
    listings = Keyword.get(opts, :seen_listings, %{})

    with true <- Enum.all?(listings, fn {_, result} -> match?({:ok, _}, result) end),
         {:ok, clients} <- Map.get(listings, row.tmux_server) do
      Foreman.SessionSeen.seen?(
        row.pane_id,
        clients,
        Map.get(previous, :seen_clients, %{}),
        false,
        DateTime.to_unix(now)
      )
    else
      _ -> false
    end
  end

  defp waiting_event(:permission), do: :permission_prompt
  defp waiting_event(:usage_limit), do: :usage_limit
  defp waiting_event(_), do: :asked

  defp report(%{
         harness: harness,
         report_state: state,
         report_seq: seq,
         report_at: %DateTime{} = at
       })
       when harness in ["claude", "pi"] and not is_nil(seq) do
    case state do
      "working" -> %{state: :working, kind: nil, seq: seq, at: seconds(at)}
      "idle" -> %{state: :idle, kind: nil, seq: seq, at: seconds(at)}
      "waiting.permission" -> %{state: :waiting, kind: :permission, seq: seq, at: seconds(at)}
      "waiting.question" -> %{state: :waiting, kind: :question, seq: seq, at: seconds(at)}
      "waiting.usage_limit" -> %{state: :waiting, kind: :usage_limit, seq: seq, at: seconds(at)}
      _ -> nil
    end
  end

  defp report(_), do: nil

  defp confirm_report(candidate, nil, current), do: {candidate, current}

  defp confirm_report(candidate, report, current) do
    conflict = {report.seq, report.at, candidate.status, candidate.kind}

    prior =
      if current[:conflict] == conflict,
        do: Map.get(current, :report_confirmation, :empty),
        else: :empty

    differs? = {candidate.status, candidate.kind} != {report.state, report.kind}

    {confirmation, _} =
      SessionStatusConfirmation.step(prior, if(differs?, do: :match, else: :reset), %{})

    current =
      Map.merge(current, %{
        conflict: conflict,
        report_identity: {report.seq, report.at},
        report_confirmation: confirmation
      })

    if confirmation == :confirmed do
      {candidate, current}
    else
      {%{
         status: report.state,
         kind: report.kind,
         signal: :report,
         rule_id: nil,
         matched_lines: []
       }, current}
    end
  end

  defp activity(%{activity: %{mark: mark} = activity}, _row, mark, _now), do: activity

  defp activity(previous, row, mark, now) do
    at =
      if not Map.has_key?(previous, :activity) and row.output_mark == mark and row.output_at,
        do: row.output_at,
        else: now

    %{mark: mark, at: at}
  end

  defp screen(row, pane, input, candidate, previous, key, now, opts) do
    saved = previous.saved_capture

    pending? =
      not is_nil(saved) and previous[:screen] != saved.output and
        DateTime.diff(now, saved.captured_at) >= 60

    recent? = previous[:screen_at] && DateTime.diff(now, previous.screen_at) < 60 && not pending?

    activity_only? =
      input.harness != "claude" or (candidate.signal == :activity and shell?(input.command))

    cond do
      activity_only? and not is_nil(previous[:screen_at]) and
          (DateTime.diff(now, previous.screen_at) < 60 or previous[:capture_key] == key) ->
        {:ok, previous.screen, previous.screen_at, previous.capture_key}

      not activity_only? and previous[:capture_key] == key and confirmed_rest?(previous) and
          recent? ->
        {:ok, previous.screen, previous.screen_at, previous.capture_key}

      true ->
        target = PaneCapture.target(row)
        target = %{target | target: Map.get(pane, :pane) || target.target}
        target = if opts[:socket], do: %{target | socket: opts[:socket]}, else: target

        case PaneCapture.read(target, opts) do
          {:ok, text} ->
            {:ok, text, now, key}

          {:error, _} when activity_only? ->
            {:ok, previous[:screen] || "", previous[:screen_at], previous[:capture_key]}

          error ->
            error
        end
    end
  end

  defp confirmed_rest?(previous) do
    (previous[:decision] == :waiting or
       (previous[:decision] == :idle and previous[:idle] == :confirmed)) and
      previous[:absent] != :once and previous[:report_confirmation] != :once and
      not Enum.any?(Map.get(previous, :rule_absence, %{}), fn {_, state} -> state == :once end)
  end

  defp shell?(command),
    do:
      Path.basename(command)
      |> String.trim_leading("-")
      |> then(&(&1 in ~w(sh bash zsh fish dash ksh tcsh csh nu pwsh powershell ash)))

  defp seconds(at), do: DateTime.to_unix(at, :microsecond) / 1_000_000
end
