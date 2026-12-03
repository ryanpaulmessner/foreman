defmodule Foreman.SessionWaiting do
  @moduledoc "Session attention requests. The repository lock serializes signals, deduplication and user clicks."
  @behaviour Foreman.Requests.Kind
  import Ecto.Query
  alias Foreman.{Repo, Requests, Sessions, PlanningSession, SessionTmux}
  alias Foreman.Requests.Request

  @impl true
  def validate(%{"reason" => reason} = facts, _)
      when reason in ~w(input permission usage_limit question) do
    if Enum.all?(
         [facts["provider"], facts["reset_at"]],
         &(is_nil(&1) or Foreman.Requests.Decision.text?(&1))
       ) do
      {:ok,
       facts
       |> Map.take(
         ~w(reason provider reset_at limit_family attach window pane pid target session_id snapshot tool tool_name questions question title)
       )
       |> Map.reject(fn {key, value} ->
         key in ~w(tool_name questions question title limit_family) and not display?(key, value)
       end)
       |> chat_question()}
    else
      {:error, :invalid_facts}
    end
  end

  def validate(_, _), do: {:error, :invalid_facts}

  # A chat question without usable text is an ordinary end of turn.
  defp chat_question(%{"reason" => "question", "question" => _} = facts), do: facts
  defp chat_question(%{"reason" => "question"} = facts), do: %{facts | "reason" => "input"}
  defp chat_question(facts), do: Map.delete(facts, "question")

  # Display-only facts from newer hooks: a malformed value is dropped, never refused.
  defp display?("tool_name", name),
    do: is_binary(name) and Regex.match?(~r/\A[A-Za-z0-9_.:-]{1,128}\z/, name)

  defp display?("questions", questions) when is_list(questions) and length(questions) in 1..4,
    do: Enum.all?(questions, &question?/1)

  defp display?("limit_family", family), do: family in ~w(opus sonnet)
  defp display?("title", title), do: label?(title, 2_000)
  defp display?("question", text), do: label?(text, 8_000)
  defp display?(_, _), do: false

  defp question?(%{"question" => text, "options" => options, "multi" => multi} = question)
       when is_boolean(multi) and is_list(options) and length(options) <= 10,
       do:
         Enum.all?(Map.keys(question), &(&1 in ~w(question options multi preview))) and
           is_boolean(Map.get(question, "preview", false)) and label?(text, 2_000) and
           Enum.all?(options, &label?(&1, 500))

  defp question?(_), do: false

  defp label?(text, max),
    do: is_binary(text) and String.trim(text) != "" and byte_size(text) <= max

  @impl true
  def enqueue(_), do: {:error, :not_executable}

  def lock(project),
    do:
      Repo.query!("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [
        "foreman:overlay:" <> project
      ])

  def ask({project, _} = key, params) do
    transaction(fn ->
      lock(project)

      with true <- Foreman.Requests.Decision.text?(params["session"]),
           {:ok, facts} <- validate(params["facts"], nil),
           # Only the board names the ticket; a hook cannot.
           {:ok, facts} <-
             target(key, params["session"], Map.delete(facts, "title"), params["facts"]) do
        existing = pending(key, params["session"])

        if turn_ended?(facts),
          do: wait_without_asking(key, params["session"], existing),
          else: ask_or_reuse(key, params, facts, existing)
      else
        false -> {:error, :session_required}
        error -> error
      end
    end)
  end

  # Questions and permission prompts carry a tool; a background agent's prompt can
  # outlive the main turn, so only tool-less waits end with it.
  defp wait_without_asking(key, session, existing) do
    for %{facts: facts} = request <- existing,
        is_nil(facts["tool"]),
        do: supersede_unquestioned(request, "session_idle")

    Sessions.signal(key, session, :waiting)
  end

  defp ask_or_reuse(key, params, facts, existing) do
    identity = Map.take(facts, ~w(reason question limit_family))

    case Enum.find(existing, &(Map.take(&1.facts, ~w(reason question limit_family)) == identity)) do
      %Request{} = request ->
        if facts["target"] == "planning",
          do: Sessions.signal(key, params["session"], :waiting)

        {:ok, request}

      _ ->
        Enum.each(
          existing,
          &supersede_unquestioned(&1, "waiting_changed")
        )

        with {:ok, request} <-
               Requests.create(key, "session_waiting", Map.put(params, "facts", facts)) do
          if facts["target"] == "planning",
            do: Sessions.signal(key, params["session"], :waiting)

          {:ok, request}
        end
    end
  end

  @doc "Open a screen-owned card under the caller's project and session locks."
  def observe_rule(row, %{signal: :rule, status: :waiting} = decision, pane)
      when row.tmux_server == "default" and not is_nil(row.project) and
             not is_nil(row.ticket) do
    existing = Foreman.AgentSessions.open_cards(row.id)
    lines = dialog_lines(decision)

    case Enum.find(
           existing,
           &(&1.facts["source"] == "rule" and &1.facts["rule_id"] == decision.rule_id)
         ) do
      %Request{} = card ->
        if card.facts["dialog_lines"] != lines do
          card
          |> Ecto.Changeset.change(facts: Map.put(card.facts, "dialog_lines", lines))
          |> Repo.update!()

          Foreman.Events.broadcast(:requests_changed, card.id)
        end

      nil ->
        dismissed? =
          Enum.any?(rule_cards(row.id), fn card ->
            card.state == "withdrawn" and card.facts["pane"] == row.pane_id and
              card.facts["pid"] == pane[:pid] and rule_matches?(card, decision)
          end)

        if existing == [] and not dismissed? and is_binary(pane[:pid]),
          do: create_rule(row, decision, pane, lines)
    end

    :ok
  end

  def observe_rule(_, _, _), do: :ok

  defp create_rule(row, decision, pane, lines) do
    facts = %{
      "reason" => if(decision.kind == :permission, do: "permission", else: "input"),
      "target" => "external",
      "window" => row.pane_id,
      "pane" => row.pane_id,
      "pid" => pane.pid,
      "session_id" => row.id
    }

    case Requests.create(
           {row.project, row.ticket},
           "session_waiting",
           %{
             "session" => row.name,
             "actor" => row.harness,
             "facts" => put_title(facts, {row.project, row.ticket})
           },
           agent_session: row
         ) do
      {:ok, card} ->
        card
        |> Ecto.Changeset.change(
          facts:
            Map.merge(card.facts, %{
              "source" => "rule",
              "rule_id" => decision.rule_id,
              "dialog_lines" => lines
            })
        )
        |> Repo.update!()

      {:error, _} ->
        :ok
    end
  end

  defp dialog_lines(decision) do
    lines = Map.get(decision, :matched_lines, [])

    lines =
      if decision.rule_id == "question" do
        Enum.drop_while(lines, fn line ->
          not Regex.match?(~r/\A\s*(?:─{3,}\s*\z|[☐☒])/u, line)
        end)
      else
        lines
      end

    lines |> Enum.take(15) |> Enum.map(&String.trim_trailing/1)
  end

  @doc "Rule cards still observing a prompt, including a withdrawn dialog not yet cleared."
  def rule_cards(session_id) do
    Repo.all(
      from r in Request,
        where:
          r.agent_session_id == ^session_id and r.kind == "session_waiting" and
            fragment("?->>'source'", r.facts) == "rule" and
            (r.state == "pending" or
               (r.state == "withdrawn" and
                  fragment("COALESCE(?->>'rule_absence', '')", r.facts) != "confirmed"))
    )
  end

  @doc "A withdrawn card suppresses only the same dialog; an open card follows its rule."
  def rule_matches?(card, decision) do
    decision.signal == :rule and decision.rule_id == card.facts["rule_id"] and
      (card.state != "withdrawn" or card.facts["dialog_lines"] == dialog_lines(decision))
  end

  @doc "Apply confirmed rule absence: close open cards and release withdrawn-dialog suppression."
  def clear_rules(row, ids) do
    for card <- rule_cards(row.id), card.id in ids do
      case card.state do
        "pending" ->
          Requests.resolve(card.id, :facts_changed, %{"reason" => "prompt_cleared"})

        "withdrawn" ->
          card
          |> Ecto.Changeset.change(facts: Map.put(card.facts, "rule_absence", "confirmed"))
          |> Repo.update!()
      end
    end

    :ok
  end

  @doc "Close rule cards whose registered session ended or moved, without reading a screen."
  def reconcile_rule_sessions do
    Repo.all(
      from r in Request,
        where:
          r.kind == "session_waiting" and r.state == "pending" and
            fragment("?->>'source'", r.facts) == "rule"
    )
    |> Enum.each(fn card ->
      transaction(fn ->
        lock(card.repo_key)
        card = Requests.get(card.id)
        pane = card.facts["pane"]

        if card.state == "pending" and card.facts["source"] == "rule" do
          case Foreman.AgentSessions.get(card.agent_session_id) do
            %{ended_at: nil, pane_id: ^pane} -> :ok
            _ -> Requests.resolve(card.id, :facts_changed, %{"reason" => "window_gone"})
          end
        end
      end)
    end)

    :ok
  end

  @doc "Reconcile agent-reported waiting with the same session-waiting cards used by asks."
  def report(row, state, kind) do
    existing =
      Enum.filter(Foreman.AgentSessions.open_cards(row.id), &(&1.kind == "session_waiting"))

    reason = if kind == "question", do: "input", else: kind
    same = if state == "waiting", do: Enum.find(existing, &(&1.facts["reason"] == reason))

    for card <- existing, is_nil(same) or card.id != same.id do
      Requests.resolve(card.id, :facts_changed, %{"reason" => "session_reported"})
    end

    cond do
      same ->
        facts =
          same.facts
          |> Map.drop(~w(rule_id dialog_lines))
          |> Map.merge(%{"source" => "report", "pane" => row.pane_id})

        facts =
          if facts["target"] == "external", do: Map.put(facts, "window", row.pane_id), else: facts

        same |> Ecto.Changeset.change(facts: report_target(facts)) |> Repo.update!()
        :ok

      state != "waiting" or is_nil(row.project) or is_nil(row.ticket) ->
        :ok

      true ->
        facts = %{
          "reason" => reason,
          "source" => "report",
          "target" => "external",
          "window" => row.pane_id,
          "pane" => row.pane_id,
          "session_id" => row.id
        }

        facts =
          case Sessions.get({row.project, row.ticket}) do
            %PlanningSession{agent_session_id: id, window: window} = planning when id == row.id ->
              Map.merge(facts, %{
                "target" => "planning",
                "window" => window,
                "session_id" => planning.session_id,
                "attach" => SessionTmux.attach_command(planning)
              })

            _ ->
              facts
          end

        case Requests.create(
               {row.project, row.ticket},
               "session_waiting",
               %{
                 "session" => row.id,
                 "actor" => row.harness,
                 "facts" => facts |> report_target() |> put_title({row.project, row.ticket})
               },
               agent_session: row
             ) do
          {:ok, card} ->
            card
            |> Ecto.Changeset.change(facts: Map.put(card.facts, "source", "report"))
            |> Repo.update!()

            :ok

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp report_target(%{"target" => "external"} = facts) do
    opts = Application.get_env(:foreman, :session_report_tmux, [])

    case SessionTmux.external_target(facts["pane"], opts) do
      {:ok, target} -> Map.merge(facts, target)
      _ -> Map.drop(facts, ~w(pid snapshot))
    end
  end

  defp report_target(facts), do: facts

  @doc "A report yielded to a non-waiting observation, or its session ended."
  def clear_report(row) do
    for card <- Foreman.AgentSessions.open_cards(row.id),
        card.kind == "session_waiting" and card.facts["source"] == "report" do
      Requests.resolve(card.id, :facts_changed, %{"reason" => "session_resumed"})
    end

    :ok
  end

  @doc "UI-only action; no agent command exposes this boundary."
  def continue(id, opts \\ []) do
    transaction(fn ->
      case Requests.get(id) do
        nil ->
          {:error, :not_found}

        request ->
          lock(request.repo_key)
          request = Requests.get(id)

          state = Enum.find(Foreman.Request.__fsm__(:states), &(to_string(&1) == request.state))
          context = %{kind: request.kind, reason: request.facts["reason"]}

          with {:pending, [send: :continue]} <- Foreman.Request.step(state, :continue, context) do
            result =
              case request.facts["target"] do
                "planning" ->
                  case Sessions.get({request.repo_key, request.bead_id}) do
                    %PlanningSession{session_id: session_id, state: :waiting, window: window} = s
                    when session_id == request.session ->
                      if window == request.facts["window"],
                        do: SessionTmux.continue_session(s, opts),
                        else: {:error, :invalid_window}

                    _ ->
                      {:error, :invalid_window}
                  end

                "external" ->
                  harness =
                    case Foreman.RequestSource.for_request(request) do
                      %{harness: harness} -> harness
                      _ -> "claude"
                    end

                  continue_external(request, Keyword.put(opts, :harness, harness))

                _ ->
                  {:error, :invalid_window}
              end

            case result do
              :ok -> {:ok, request}
              error -> error
            end
          else
            _ -> {:error, :invalid}
          end
      end
    end)
  end

  defp continue_external(%{facts: %{"source" => "report"} = facts} = request, opts) do
    pane = facts["pane"]

    with %{ended_at: nil, pane_id: ^pane} <- Foreman.AgentSessions.get(request.agent_session_id),
         true <- is_binary(facts["pid"]) and is_binary(facts["snapshot"]) do
      SessionTmux.continue_external(facts, opts)
    else
      _ -> {:error, :invalid_window}
    end
  end

  defp continue_external(request, opts), do: SessionTmux.continue_external(request.facts, opts)

  @doc """
  UI-only: shows the waiting session in the user's tmux client and brings the
  terminal app forward. The request stays pending; the session's hooks resolve it.
  """
  def open(id, opts \\ []) do
    with %Request{kind: "session_waiting", state: "pending"} = request <- Requests.get(id),
         :ok <-
           on_target(
             request,
             &SessionTmux.open_session(&1, opts),
             &SessionTmux.open_external(&1, opts)
           ) do
      :ok
    else
      nil -> {:error, :not_found}
      %Request{} -> {:error, :invalid}
      error -> error
    end
  end

  @doc """
  UI-only: answers the session from its card by typing into its pane, then records
  the request answered. A single-select question prompt takes `{:option, i}` or
  `{:other, text}` and refuses with `:prompt_changed` unless the pane still shows
  that exact prompt. A chat question takes `{:text, text}` and refuses with
  `:prompt_busy` unless the pane shows Claude's empty, idle input. The answer
  itself is not stored.
  """
  def reply(id, choice, opts \\ []) do
    transaction(fn ->
      with %Request{} = request <- Requests.get(id),
           _ <- lock(request.repo_key),
           %Request{state: "pending"} = request <- Requests.get(id),
           {:answered, [send: effect]} <-
             Foreman.Request.step(:pending, :reply, Requests.context(request)),
           :ok <- type(effect, request, choice, opts) do
        Requests.resolve(id, :reply, %{"reason" => "answered_in_foreman"})
      else
        nil -> {:error, :not_found}
        {:error, reason} when is_atom(reason) -> {:error, reason}
        _ -> {:error, :invalid}
      end
    end)
  end

  defp type(:answer, %{facts: %{"questions" => [question]}} = request, choice, opts),
    do:
      on_target(
        request,
        &SessionTmux.answer_session(&1, question, choice, opts),
        &SessionTmux.answer_external(&1, question, choice, opts)
      )

  defp type(:prompt, request, {:text, text}, opts),
    do:
      on_target(
        request,
        &SessionTmux.reply_session(&1, text, opts),
        &SessionTmux.reply_external(&1, text, opts)
      )

  defp type(_, _, _, _), do: {:error, :invalid}

  defp on_target(
         %Request{facts: %{"target" => "planning", "window" => window}} = request,
         planning,
         _
       ) do
    case Sessions.get({request.repo_key, request.bead_id}) do
      %PlanningSession{session_id: id, window: ^window, state: state} = session
      when id == request.session and state in [:starting, :running, :waiting] ->
        planning.(session)

      _ ->
        {:error, :window_gone}
    end
  end

  defp on_target(%Request{facts: %{"target" => "external"} = facts}, _, external),
    do: external.(facts)

  defp on_target(_, _, _), do: {:error, :window_gone}

  def reconcile_external(opts \\ []) do
    Repo.all(from r in Request, where: r.kind == "session_waiting" and r.state == "pending")
    |> Enum.reject(&(&1.facts["source"] == "rule"))
    |> Enum.filter(&(&1.facts["target"] == "external" or &1.facts["source"] == "report"))
    |> Enum.each(fn request ->
      transaction(fn ->
        lock(request.repo_key)

        if request.facts["source"] == "report" do
          pane = request.facts["pane"]

          case Foreman.AgentSessions.get(request.agent_session_id) do
            %{ended_at: nil, pane_id: ^pane} -> :ok
            _ -> supersede_unquestioned(request, "window_gone")
          end
        else
          case SessionTmux.external_target(request.facts["window"], opts) do
            {:ok, facts} ->
              if Map.take(facts, ~w(pane pid snapshot)) !=
                   Map.take(request.facts, ~w(pane pid snapshot)),
                 do: supersede_unquestioned(request, "session_resumed")

            {:error, :tmux_unavailable} ->
              :ok

            _ ->
              supersede_unquestioned(request, "window_gone")
          end
        end
      end)
    end)

    :ok
  end

  def clear(key, session) do
    for request <- pending(key, session),
        do: supersede_unquestioned(request, "session_resumed")

    :ok
  end

  # A card question resumes the agent, not the request. Keep that conversation
  # pending across fresh hooks, but not after the session window is gone.
  defp supersede_unquestioned(request, reason) do
    transaction(fn ->
      lock(request.repo_key)

      if reason == "window_gone" or not Foreman.CardMessages.questioned?(request.id),
        do: Requests.resolve(request.id, :facts_changed, %{"reason" => reason})
    end)
  end

  def pending({project, ticket}, session) do
    row = Foreman.AgentSessions.get(session) || Foreman.AgentSessions.live_by_name(session)
    ids = if row, do: [row.id], else: []

    Repo.all(
      from r in Request,
        where:
          r.repo_key == ^project and r.bead_id == ^ticket and
            (r.session == ^session or r.agent_session_id in ^ids) and
            r.kind == "session_waiting" and r.state == "pending"
    )
  end

  defp turn_ended?(facts),
    do: facts["target"] == "planning" and facts["reason"] == "input" and is_nil(facts["tool"])

  defp target(key, id, facts, original) do
    case Sessions.get(key) do
      %PlanningSession{session_id: ^id, state: state, window: window} = s
      when state in [:starting, :running, :waiting] and not is_nil(window) ->
        {:ok,
         facts
         |> Map.merge(%{
           "target" => "planning",
           "session_id" => id,
           "window" => window,
           "attach" => SessionTmux.attach_command(s)
         })
         |> put_title(key)}

      _ when key == {"__foreman__", "coordinator"} ->
        {:error, :unknown_session}

      _ ->
        if match?({:ok, _}, Ecto.UUID.cast(id)) and not is_nil(Repo.get(PlanningSession, id)) do
          {:error, :unknown_session}
        else
          with {:ok, target} <- SessionTmux.external_target(original["window"]) do
            {:ok, facts |> Map.merge(target) |> put_title(key)}
          end
        end
    end
  end

  # The ticket's title, so the card names the session in words.
  defp put_title(facts, {project, ticket}) do
    title =
      Repo.one(
        from b in "beads",
          where: b.repo_key == ^project and b.bead_id == ^ticket,
          select: fragment("?->>'title'", b.raw)
      )

    if is_binary(title) and title != "",
      do: Map.put(facts, "title", String.slice(title, 0, 200)),
      else: facts
  end

  defp transaction(fun) do
    case Repo.transaction(fun) do
      {:ok, result} -> result
      {:error, reason} -> {:error, reason}
    end
  end
end
