defmodule Foreman.AgentCommands do
  @moduledoc "Stable command envelope and transactional idempotency for HTTP/replay races."
  import Ecto.Query
  alias Foreman.{Agent, AgentCatalog, Overlay, Repo}

  # A session capture is an idempotent upsert of up to 1 MB of pane text: it keeps no receipt.
  @without_receipt [
    "show",
    "ls",
    "wait",
    "session_capture",
    "session_explain",
    "send_status"
  ]

  def execute(request) do
    if write?(request), do: write(request), else: command(request)
  end

  @doc "True for a command that runs once per request id (every command but reads and captures)."
  def write?(request), do: request["action"] not in @without_receipt

  defp write(%{"request_id" => id} = request) do
    case Ecto.UUID.dump(id) do
      {:ok, uuid} ->
        result =
          Repo.transaction(
            fn ->
              Repo.query!("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [
                "foreman:request:" <> id
              ])

              case Repo.one(
                     from r in "agent_receipts",
                       where: r.request_id == ^uuid,
                       select: %{request: r.request, status: r.status, body: r.body}
                   ) do
                nil ->
                  {status, body} = command(request)

                  if request["action"] in ["coordinator", "coordinator_note", "session_report"] and
                       status != 200,
                     do: Repo.rollback({status, body})

                  if status not in [404, 503] do
                    Repo.insert_all("agent_receipts", [
                      %{request_id: uuid, request: request, status: status, body: body}
                    ])
                  end

                  {status, body}

                %{request: ^request, status: status, body: body} ->
                  {status, body}

                _ ->
                  {422, %{error: "request_id_reused"}}
              end
            end,
            timeout: 35_000
          )

        case result do
          {:ok, response} -> response
          {:error, {status, body}} -> {status, body}
        end

      _ ->
        {422, %{error: "invalid_request_id"}}
    end
  end

  defp write(request), do: write(Map.put(request, "request_id", Ecto.UUID.generate()))

  defp command(%{"action" => "answer", "payload" => attrs} = request) when is_map(attrs) do
    result =
      if request["update"],
        do: Foreman.Answers.update(request["update"], attrs),
        else: Foreman.Answers.create(attrs)

    case result do
      {:ok, answer} ->
        {200, %{id: answer.id, url: "/answers?id=" <> answer.id}}

      {:error, :not_found} ->
        {404, %{error: "answer_not_found"}}

      {:error, _} ->
        {422, %{error: "invalid_answer: question, body and actor are required; at most 20 links"}}
    end
  end

  defp command(%{"action" => "answer"}), do: {422, %{error: "invalid_answer"}}

  defp command(%{"action" => "coordinator_note"} = request) do
    case Foreman.CoordinatorNote.send(request["actor"], request["session"], request["text"]) do
      {:ok, result} ->
        {200, result}

      {:error, :coordinator_only} ->
        {422,
         %{
           error: "coordinator_only",
           message: "Only a coordinator can send this note. Use FOREMAN_ACTOR=claude."
         }}

      {:error, _} ->
        {422,
         %{
           error: "invalid_note",
           message:
             "Supply a session name and a note. The full message must be at most 2000 bytes."
         }}
    end
  end

  defp command(%{"action" => "send"} = request) do
    case Foreman.SessionSends.send(request) do
      {:ok, body} -> {200, body}
      {:error, refusal} -> {422, refusal}
    end
  end

  defp command(%{"action" => "send_status"} = request) do
    case Foreman.SessionSends.status(request["note_id"]) do
      {:ok, body} -> {200, body}
      {:error, refusal} -> {404, refusal}
    end
  end

  defp command(%{"action" => "session_explain"} = request) do
    case Foreman.SessionExplain.read(request["name"]) do
      {:ok, result} -> {200, result}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "session_report"} = request) do
    case Foreman.SessionReport.accept(request) do
      {:ok, body} ->
        {200, body}

      {:error, :unknown_session} ->
        {422, %{error: "unknown_session", message: "No live session has this registered name."}}

      {:error, reason} ->
        {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "session_register"} = request) do
    case Foreman.SessionRegistry.register(request) do
      {:ok, body} -> {200, body}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "session_capture"} = request) do
    case Foreman.SessionCaptures.record_exit(request) do
      {:ok, _} -> {200, %{saved: true}}
      {:unknown, warning} -> {422, %{error: "unknown_session", message: warning}}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "coordinator"} = request) do
    case Foreman.Sessions.coordinator_command(request) do
      {:ok, body} -> {200, body}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "card_reply", "id" => id} = request) do
    case Foreman.CardMessages.reply(id, request["actor"], request["session"], request["body"]) do
      {:ok, message} -> {200, %{id: message.id, request_id: message.request_id}}
      {:error, :not_found} -> {404, %{error: :not_found}}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "card_reply"}), do: {422, %{error: :invalid_message}}

  defp command(%{"action" => "ask_update", "id" => id} = request) do
    case Foreman.Requests.update(
           id,
           request["actor"] || "user",
           request["session"],
           request["facts"]
         ) do
      {:ok, updated} -> {200, %{id: updated.id, state: updated.state}}
      {:error, :not_found} -> {404, %{error: "not_found"}}
      {:error, reason} when is_map(reason) -> {422, reason}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "withdraw", "id" => id} = request) do
    case Foreman.Requests.withdraw(
           id,
           request["actor"] || "user",
           request["session"],
           request["reason"]
         ) do
      {:ok, result} -> {200, %{id: result.id, state: result.state}}
      {:error, :not_found} -> {404, %{error: "not_found"}}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  defp command(%{"action" => "wait", "id" => id}) do
    case Foreman.Requests.get(id) do
      nil -> {404, %{error: "not_found"}}
      request -> {200, request |> Jason.encode!() |> Jason.decode!()}
    end
  end

  defp command(%{"action" => "ls"} = request) do
    rows =
      for table <- ["tickets", "epics"],
          row <-
            Repo.all(from r in table, select: %{repo: r.repo_key, id: r.bead_id, stage: r.stage}),
          is_nil(request["project"]) or row.repo == request["project"],
          is_nil(request["stage"]) or row.stage == request["stage"],
          do: row

    in_scope = &(is_nil(request["project"]) or &1.repo == request["project"])

    {200,
     %{
       jumps: Enum.filter(Foreman.Priority.pending_jumps(), in_scope),
       priority_overrides: Enum.filter(Foreman.Priority.overrides(), in_scope),
       items: Enum.sort_by(rows, &{&1.repo, Foreman.Beads.Id.sort_key(&1.id)})
     }}
  end

  defp command(%{"project" => "__foreman__", "id" => "coordinator", "action" => action} = request)
       when action in ["ask", "session_resumed", "session_activity"] do
    key = Foreman.Sessions.coordinator_key()

    result =
      case action do
        "ask" ->
          if request["request_kind"] == "session_waiting",
            do: Foreman.SessionWaiting.ask(key, request),
            else: {:error, :invalid_command}

        _ ->
          event = if action == "session_activity", do: :activity, else: :resumed
          Foreman.Sessions.signal(key, request["session"], event, request["resume_tool"])
      end

    case result do
      {:ok, %Foreman.Requests.Request{} = ask} ->
        {200, %{id: ask.id, state: ask.state} |> session_warning(ask, request)}

      {:ok, session} ->
        {200, %{state: session.state}}

      {:error, reason} ->
        {422, %{error: reason}}
    end
  end

  defp command(request) do
    catalog = AgentCatalog.list()

    key =
      if is_binary(request["repo"]) and is_binary(request["id"]),
        do: {:ok, {request["repo"], request["id"]}},
        else: AgentCatalog.resolve(request, catalog)

    with {:ok, {repo, id} = key} <- key do
      case request["action"] do
        "ask" ->
          Agent.ensure_entity(key)

          case Foreman.Requests.ask(key, request["request_kind"], request) do
            {:ok, %Foreman.PlanningSession{} = session} ->
              {200, %{state: session.state}}

            {:ok, ask} ->
              body = %{id: ask.id, state: ask.state} |> session_warning(ask, request)

              {200,
               if(ask.standing_answer,
                 do: Map.put(body, :standing_answer, ask.standing_answer),
                 else: body
               )}

            {:error, %{error: _} = refusal} ->
              {422, refusal}

            {:error, reason} when reason in [:not_committed, :ticket_finished] ->
              row = Overlay.get(key)

              {422,
               %{
                 error: reason,
                 stage: row.stage,
                 next_command: Foreman.StageGuidance.next(row.stage, id, request["actor"])
               }}

            {:error, :expected_old_head_required} ->
              {422,
               %{
                 error: "expected_old_head_required",
                 message:
                   "Supply --expected-old-head with the current remote commit before you update this branch."
               }}

            {:error, :open_pr_required} ->
              {422,
               %{
                 error: "open_pr_required",
                 message: "This ticket already has an open PR. Select a branch with an open PR."
               }}

            {:error, :not_found} ->
              {404, %{error: "not_found"}}

            {:error, reason} ->
              {422, %{error: reason}}
          end

        action when action in ["session_resumed", "session_activity"] ->
          event = if action == "session_activity", do: :activity, else: :resumed

          case Foreman.Sessions.signal(key, request["session"], event, request["resume_tool"]) do
            {:ok, session} -> {200, %{state: session.state}}
            {:error, reason} -> {422, %{error: reason}}
          end

        "event" ->
          Agent.event(repo, id, request)

        "show" ->
          case Agent.ensure_entity(key) do
            nil ->
              {404, %{error: "not_found"}}

            row ->
              {200,
               %{
                 repo: repo,
                 id: id,
                 stage: row.stage,
                 allowed: Overlay.allowed_events(key),
                 history: Overlay.history(key)
               }}
          end

        action when action in ["attach", "detach"] ->
          with {:ok, epic} <-
                 AgentCatalog.resolve(
                   %{
                     "id" => request["epic"],
                     "kind" => "epic",
                     "project" => request["epic_project"],
                     "cwd" => request["cwd"]
                   },
                   catalog
                 ) do
            Agent.link(key, epic, action)
          else
            {:error, :unknown_project} -> {404, %{error: :unknown_project}}
            {:error, reason} -> {422, %{error: reason}}
          end

        _ ->
          {422, %{error: "invalid_command"}}
      end
    else
      {:error, :unknown_project} -> {404, %{error: :unknown_project}}
      {:error, reason} -> {422, %{error: reason}}
    end
  end

  # Accepted, but no session row matched (Decision 5). Not `warning`: that key means
  # the ask was not accepted.
  defp session_warning(body, %{agent_session_id: nil}, request),
    do:
      Map.put(
        body,
        :session_warning,
        Foreman.AgentSessions.unknown_warning(request["session"], request["tmux_pane"])
      )

  defp session_warning(body, _ask, _request), do: body
end
