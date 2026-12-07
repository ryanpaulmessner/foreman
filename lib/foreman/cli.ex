defmodule Foreman.CLI do
  @moduledoc "Agent escript: offline ticket files plus best-effort server-backed overlay commands."
  @ticket %{
    "dispatch" => "dispatch",
    "progress" => "progress",
    "report" => "report",
    "review" => "review",
    "changes" => "request_changes",
    "commit" => "commit",
    "abandon" => "abandon",
    "revive" => "revive"
  }
  @epic %{
    "create" => "create",
    "spec" => "start_spec",
    "approve" => "approve_spec",
    "ticket" => "ticket",
    "abandon" => "abandon",
    "revive" => "revive"
  }
  @switches [
    name: :string,
    state: :string,
    kind: :string,
    seq: :integer,
    started_at: :string,
    parent: :string,
    pi_session: :string,
    all_coordinators: :boolean,
    pane: :string,
    reason: :string,
    provider: :string,
    reset_at: :string,
    head: :string,
    body_file: :string,
    pr: :integer,
    worktree: :string,
    remote_branch: :string,
    question: :string,
    step: :keep,
    item: :keep,
    item_detail: :keep,
    key: :string,
    option: :keep,
    option_detail: :keep,
    recommendation: :string,
    text: :string,
    doc: :keep,
    image: :keep,
    artifact: :string,
    url: :string,
    walkthrough: :string,
    video: :string,
    look_at: :string,
    scratchpad: :string,
    timeout: :integer,
    wait: :boolean,
    any: :boolean,
    json: :boolean,
    actor: :string,
    session: :string,
    project: :string,
    repo: :string,
    window: :string,
    coordinator: :string,
    harness: :string,
    model: :string,
    workdir: :string,
    branch: :string,
    base: :string,
    base_ok: :boolean,
    expected_old_head: :string,
    force_with_lease: :boolean,
    no_try_it: :string,
    brief: :string,
    report: :string,
    path: :string,
    sha: :string,
    title: :string,
    spec: :string,
    design: :string,
    beads_epic_id: :string,
    epic: :string,
    epic_project: :string,
    stage: :string
  ]

  def main(args) do
    # Postgres connection supervisors may exit asynchronously. They must not
    # propagate a linked exit into the agent-facing escript.
    Process.flag(:trap_exit, true)
    # Do not boot Foreman.Application: an agent must not become a web/worker node.
    Application.ensure_all_started(:req)
    Application.ensure_all_started(:postgrex)
    Logger.configure(level: :emergency)
    System.halt(run(args))
  end

  def run(args, opts \\ []) do
    cond do
      "--help" in Enum.take_while(args, &(&1 != "--")) ->
        Foreman.CLIHelp.run(help_command(args))

      List.first(args) == "help" ->
        Foreman.CLIHelp.run(tl(args))

      Enum.take(args, 2) == ["session", "explain"] ->
        Foreman.SessionExplainCLI.run(Enum.drop(args, 2), opts)

      List.first(args) == "coordinator" ->
        Foreman.CoordinatorCLI.run(tl(args), opts)

      List.first(args) == "session-hook" ->
        session_hook(tl(args), opts)

      List.first(args) == "adopt" ->
        Foreman.AdoptCLI.run(tl(args), opts)

      List.first(args) == "doc" ->
        Foreman.DocCLI.run(tl(args), opts)

      Foreman.TicketCLI.command?(args, opts) ->
        Foreman.TicketCLI.run(args, opts)

      true ->
        run_overlay(List.delete(args, "--overlay"), opts)
    end
  rescue
    _ -> warn(args, "foreman unavailable; agent may continue")
  catch
    :exit, _ -> warn(args, "foreman unavailable; agent may continue")
  end

  defp help_command(args) do
    args = List.delete(args, "--help")

    Foreman.CLIHelp.commands()
    |> Enum.map(fn {name, _, _, _} -> String.split(name) end)
    |> Enum.filter(&(Enum.take(args, length(&1)) == &1))
    |> Enum.max_by(&length/1, fn -> Enum.take(args, 1) end)
  end

  defp session_hook([event, id | args], opts) do
    input = Keyword.get_lazy(opts, :hook_input, fn -> IO.read(:stdio, :eof) end)

    with {:ok, input} <- Jason.decode(input),
         {:ok, %{request: request}} <- parse(["ask", "session_waiting", id | args]) do
      request =
        request |> Map.put("request_id", Ecto.UUID.generate()) |> Map.put("transient", true)

      case Foreman.SessionHooks.facts(event, input) do
        {:waiting, facts} ->
          Foreman.CLITransport.deliver(Map.put(request, "facts", facts), opts)

        {:resumed, tool} ->
          Foreman.CLITransport.deliver(
            request |> Map.put("action", "session_resumed") |> Map.put("resume_tool", tool),
            opts
          )

        :activity ->
          Foreman.CLITransport.deliver(Map.put(request, "action", "session_activity"), opts)

        :ignore ->
          :ok
      end
      |> case do
        {_, body} ->
          if "--json" in args, do: IO.puts(Jason.encode!(body)), else: diagnostics(body)

        :ok ->
          :ok
      end
    end

    0
  end

  defp session_hook(_, _), do: 0

  defp run_overlay(args, opts) do
    case parse(args) do
      {:ok, %{request: %{"action" => "send"} = request, json: json?}} ->
        Foreman.SendCLI.run(Map.put(request, "request_id", Ecto.UUID.generate()), json?, opts)

      {:ok, %{request: request, json: json?}} ->
        request = Map.put(request, "request_id", Ecto.UUID.generate())

        {code, body} =
          if request["action"] == "wait" do
            started_at = wait_now(opts)
            deadline = started_at + request["timeout"] * 1_000
            wait(request, opts, deadline, :waiting, nil, %{started_at: started_at})
          else
            Foreman.CLITransport.deliver(request, opts)
          end

        if "--json" not in args, do: diagnostics(body)

        cond do
          not json? and is_binary(body["request_id"]) and
              body["kind"] in [
                "queued",
                "unknown",
                "not_saved",
                "token_missing",
                "token_rejected",
                "too_large"
              ] ->
            IO.puts(body["request_id"])

          request["action"] == "session_capture" and code == 0 and is_nil(body["warning"]) ->
            :ok

          request["action"] == "wait" or json? ->
            IO.puts(Jason.encode!(body))

          request["action"] == "ask" and is_binary(body["id"]) and is_nil(body["standing_answer"]) ->
            IO.puts(body["id"])

          true ->
            output = format(body)

            if request["action"] in ["ask", "ask_update"] and is_binary(body["request_id"]) and
                 not String.contains?(output, body["request_id"]),
               do: IO.puts(body["request_id"])

            IO.puts(output)
        end

        # Accepted without a known session (Decision 5): stdout stays the request ID.
        if request["action"] == "ask" and is_binary(body["session_warning"]),
          do: IO.puts(:stderr, body["session_warning"])

        cond do
          request["action"] == "wait" -> result_code(body, code)
          Foreman.CLITransport.confirmed?(request) -> result_code(body, code)
          request["action"] == "ask" -> 0
          true -> code
        end

      {:error, message} when is_binary(message) ->
        warn(args, message)

      {:error, _} ->
        warn(args, "usage: foreman <verb> <id> [options]; see docs/sessions/bb-cli.md")
    end
  rescue
    File.Error -> warn(args, "usage: cannot read the input file; check the path")
    _ -> warn(args, "foreman unavailable; agent may continue")
  catch
    :exit, _ -> warn(args, "foreman unavailable; agent may continue")
  end

  defp wait(request, opts, deadline, state, snapshot, timing) do
    body = poll_wait(request, opts)
    timing = Map.put(timing, :now, wait_now(opts))
    {next, effects} = Foreman.RequestWait.step(state, {:response, body}, timing)

    timing =
      Enum.reduce(effects, timing, fn
        {:remember, :outage}, data -> Map.put(data, :outage_started_at, data.now)
        {:remember, :warning}, data -> Map.put(data, :last_warning_at, data.now)
        _, data -> data
      end)

    if {:warn, :unavailable} in effects,
      do: IO.puts(:stderr, "warning: wait poll failed; retrying until the deadline")

    if {:recover, :available} in effects, do: IO.puts(:stderr, "wait polling recovered")

    if {:warn, :not_found_yet} in effects,
      do: IO.puts(:stderr, "not_found_yet: request has not reached the board; polling")

    snapshot = if Foreman.RequestWait.snapshot?(nil, body), do: body, else: snapshot

    case {next, effects} do
      {:finished, _} ->
        {0, body}

      {state, _} when state in [:waiting, :retrying, :not_found_yet] ->
        remaining = deadline - wait_now(opts)

        if remaining <= 0 do
          finish_wait(request, snapshot || body, state, timing, opts)
        else
          receive do
          after
            min(remaining, Keyword.get(opts, :poll_interval, 500)) ->
              if wait_now(opts) >= deadline do
                finish_wait(request, snapshot || body, state, timing, opts)
              else
                wait(request, opts, deadline, state, snapshot, timing)
              end
          end
        end
    end
  end

  @doc "The CLI spec's exit code for a result kind (decision 6), or `fallback`."
  def result_code(body, fallback) do
    Map.get(
      %{
        "saved" => 0,
        "queued" => 0,
        "usage" => 2,
        "out_of_order" => 3,
        "refused" => 4,
        "unknown" => 5,
        "not_saved" => 6,
        "token_missing" => 7,
        "token_rejected" => 7,
        "too_large" => 8,
        "unavailable" => 10
      },
      body["kind"],
      fallback
    )
  end

  defp wait_now(opts),
    do: Keyword.get(opts, :monotonic_time, fn -> System.monotonic_time(:millisecond) end).()

  defp poll_wait(%{"ids" => ids} = request, opts) do
    bodies =
      Enum.map(ids, fn id ->
        {_, body} =
          request |> Map.delete("ids") |> Map.put("id", id) |> Foreman.CLITransport.deliver(opts)

        if body["error"] == "not_found",
          do: Map.merge(body, %{"id" => id, "ids" => ids}),
          else: body
      end)

    Enum.find(bodies, &Foreman.RequestWait.resolved?(nil, &1)) ||
      Enum.find(bodies, &(not Foreman.RequestWait.snapshot?(nil, &1))) || hd(bodies)
  end

  defp poll_wait(request, opts) do
    {_, body} = Foreman.CLITransport.deliver(request, opts)
    body
  end

  defp finish_wait(request, body, state, timing, opts) do
    timing = Map.put(timing, :now, wait_now(opts))
    {:finished, effects} = Foreman.RequestWait.step(state, {:timeout, body}, timing)

    if {:reply, :result} in effects,
      do: {4, body},
      else: wait_timeout(request, body)
  end

  defp wait_timeout(request, body) do
    body = if request["ids"], do: Map.put(body, "ids", request["ids"]), else: body

    cond do
      Foreman.RequestWait.snapshot?(nil, body) ->
        {9, body}

      Foreman.RequestWait.missing?(nil, body) ->
        message = "request has not reached the board yet"

        {9,
         Map.merge(body, %{
           "kind" => "not_found_yet",
           "error" => "not_found_yet",
           "message" => message,
           "warning" => message,
           "hint" => "foreman wait #{request["id"] || "--any " <> Enum.join(request["ids"], " ")}"
         })}

      true ->
        {result_code(body, 10), body}
    end
  end

  defp diagnostics(%{"kind" => "saved"}), do: :ok
  defp diagnostics(body) when not is_map_key(body, "kind"), do: :ok
  # A card read back by wait has its own "kind" (decision, push, …) and no message.
  defp diagnostics(body) when not is_map_key(body, "message"), do: :ok

  defp diagnostics(body) do
    IO.puts(:stderr, "error: #{body["message"]}")
    IO.puts(:stderr, "hint: #{body["hint"]}")
  end

  defp warn(args, message) do
    kind =
      if String.starts_with?(message, "foreman unavailable"), do: "unavailable", else: "usage"

    body = %{kind: kind, message: message, warning: message, hint: "foreman help"}

    if "--json" in args or List.first(args) == "wait" do
      IO.puts(Jason.encode!(body))
    else
      IO.puts(:stderr, "error: " <> message)
      IO.puts(:stderr, "hint: foreman help")
    end

    {_, positional, _} = OptionParser.parse(args, strict: @switches)

    if List.first(positional) in [
         "ask",
         "withdraw",
         "card-reply",
         "answer",
         "epic",
         "wait",
         "send"
       ] and
         Enum.take(positional, 2) != ["ask", "session_waiting"],
       do: result_code(%{"kind" => kind}, 0),
       else: 0
  end

  defp format(%{"id" => id, "url" => url}),
    do:
      id <>
        " " <>
        String.trim_trailing(System.get_env("FOREMAN_URL", "http://127.0.0.1:4747"), "/") <> url

  defp format(%{"stage" => stage, "next_command" => command} = body),
    do: "#{body["error"] || "Command refused"}; current stage: #{stage}; next: #{command}"

  defp format(%{"error" => "not_pending", "state" => state}),
    do: "Card cannot be updated; current state: #{state}"

  defp format(%{"standing_answer" => _} = body), do: Jason.encode!(body)

  defp format(%{"error" => "card_unclear", "missing" => missing}),
    do: "card_unclear: Missing " <> Enum.join(missing, ", ")

  defp format(%{"error" => code, "message" => message}),
    do: code <> ": " <> message

  defp format(%{"warning" => warning}), do: "warning: " <> warning

  defp format(%{"stage" => stage, "allowed" => allowed}),
    do: "stage: #{stage}; allowed: #{Enum.join(allowed, ", ")}"

  defp format(%{"stage" => stage}), do: "stage: #{stage}"
  defp format(body), do: Jason.encode!(body)

  defp request_identity(opts, defaults) do
    %{
      "actor" => opts[:actor] || defaults[:actor] || System.get_env("FOREMAN_ACTOR", "user"),
      "session" => opts[:session] || defaults[:session] || System.get_env("FOREMAN_SESSION"),
      "project" => opts[:project] || opts[:repo],
      "cwd" => defaults[:cwd] || File.cwd!()
    }
  end

  defp tmux_pane(defaults), do: defaults[:tmux_pane] || System.get_env("TMUX_PANE")

  # The exit save (spec Decision 15): the launch command runs this in the agent's own pane
  # after the agent ends. tmux finds its server from `$TMUX`.
  defp session_capture(opts, defaults) do
    pane = opts[:pane] || tmux_pane(defaults)
    capture = Keyword.get(defaults, :capture_pane, &capture_pane/1)

    with true <- is_binary(pane) and Regex.match?(~r/\A%\d+\z/, pane),
         {:ok, output} <- capture.(pane) do
      identity = tmux_identity(Keyword.put(defaults, :tmux_pane, pane))

      {:ok,
       %{
         request:
           Map.merge(identity, %{
             "action" => "session_capture",
             "session" => opts[:name] || System.get_env("FOREMAN_SESSION"),
             "output" => output,
             "transient" => true
           }),
         json: opts[:json] || false
       }}
    else
      false -> {:error, "session capture needs --pane <%id> outside tmux"}
      _ -> {:error, "Cannot read pane #{pane}. Nothing was saved."}
    end
  end

  defp capture_pane(pane) do
    case System.cmd("tmux", Foreman.PaneCapture.args(pane)) do
      {output, 0} -> {:ok, String.replace_invalid(output)}
      _ -> :error
    end
  rescue
    ErlangError -> :error
  end

  # The asking (or dispatching) pane and its tmux server, so the board can find the
  # session row behind it. `$TMUX` is "<socket path>,<pid>,<session>".
  defp tmux_identity(defaults) do
    tmux = Keyword.get_lazy(defaults, :tmux, fn -> System.get_env("TMUX") end)

    %{
      "tmux_pane" => tmux_pane(defaults),
      "tmux_socket" => if(is_binary(tmux) and tmux != "", do: hd(String.split(tmux, ",")))
    }
  end

  defp ask_facts("batch", opts, cwd) do
    details = Map.new(Keyword.get_values(opts, :item_detail), &pair/1)

    items =
      Enum.map(Keyword.get_values(opts, :item), fn value ->
        {id, label} = pair(value)
        item = %{"id" => id, "label" => label}
        if details[id], do: Map.put(item, "detail", details[id]), else: item
      end)

    ask_facts("decision", opts, cwd)
    |> Map.take(~w(question text docs))
    |> Map.put("items", items)
  end

  defp ask_facts("chore", opts, _cwd) do
    %{
      "question" => opts[:question],
      "text" => opts[:text],
      "steps" => Keyword.get_values(opts, :step),
      "key" => opts[:key]
    }
  end

  defp ask_facts("review_ui", opts, cwd) do
    %{
      "question" => opts[:question],
      "text" => opts[:text],
      "artifact" => opts[:artifact],
      "url" => opts[:url],
      "sha" => opts[:sha],
      "walkthrough" => read_walkthrough(opts[:walkthrough], cwd),
      "walkthrough_path" => if(opts[:walkthrough], do: Path.expand(opts[:walkthrough], cwd)),
      "video" => if(opts[:video], do: Path.expand(opts[:video], cwd)),
      "look_at" => opts[:look_at],
      "scratchpad" => if(opts[:scratchpad], do: Path.expand(opts[:scratchpad], cwd)),
      "images" =>
        Foreman.ReviewImageInput.expand(Keyword.get_values(opts, :image), cwd, opts[:look_at])
    }
  end

  defp ask_facts("session_waiting", opts, _cwd),
    do: %{
      "reason" => opts[:reason],
      "window" => opts[:window],
      "provider" => opts[:provider],
      "reset_at" => opts[:reset_at]
    }

  defp ask_facts("open_pr", opts, _cwd) do
    %{
      "head_branch" => opts[:head],
      "expected_sha" => opts[:sha],
      "base_branch" => opts[:base],
      "base_ok" => opts[:base_ok],
      "title" => opts[:title],
      "body" => File.read!(opts[:body_file])
    }
    |> Map.reject(fn {key, value} -> key == "base_ok" and is_nil(value) end)
  end

  defp ask_facts("merge", opts, _cwd), do: %{"number" => opts[:pr], "expected_sha" => opts[:sha]}

  defp ask_facts("push", opts, _cwd) do
    %{
      "worktree" => opts[:worktree],
      "local_branch" => opts[:branch],
      "expected_sha" => opts[:sha],
      "remote_branch" => opts[:remote_branch],
      "expected_old_head" => opts[:expected_old_head],
      "force_with_lease" => opts[:force_with_lease],
      "no_try_it" => opts[:no_try_it]
    }
    |> Map.reject(fn {key, value} ->
      key in ["expected_old_head", "force_with_lease", "no_try_it"] and is_nil(value)
    end)
  end

  # Any other kind is sent with decision facts (the server refuses unknown kinds).
  defp ask_facts(_, opts, cwd) do
    facts = %{
      "question" => opts[:question],
      "options" => Keyword.get_values(opts, :option),
      "recommendation" => opts[:recommendation],
      "text" => opts[:text]
    }

    facts =
      case Keyword.get_values(opts, :option_detail) do
        [] ->
          facts

        details ->
          parsed =
            Map.new(details, fn detail ->
              [option, text] = String.split(detail, "=", parts: 2)
              {option, text}
            end)

          Map.put(facts, "option_details", parsed)
      end

    # The board resolves a relative --doc against the ticket's repo, so a file
    # that exists relative to the asker's worktree is sent as its absolute path.
    case Keyword.get_values(opts, :doc) do
      [] ->
        facts

      docs ->
        Map.put(
          facts,
          "docs",
          Enum.map(docs, fn doc ->
            full = Path.expand(doc, cwd)
            if Path.type(doc) == :relative and File.regular?(full), do: full, else: doc
          end)
        )
    end
  end

  defp read_walkthrough(nil, _cwd), do: nil

  defp read_walkthrough(path, cwd) do
    path = Path.expand(path, cwd)

    with {:ok, %{size: size}} when size <= 1_000_000 <- File.stat(path),
         {:ok, bytes} <- File.read(path),
         {:ok, value} <- Jason.decode(bytes) do
      value
    else
      _ -> nil
    end
  end

  defp pair(value) do
    [id, text] = String.split(value, "=", parts: 2)
    {id, text}
  end

  defp valid_items?(opts) do
    items = Keyword.get_values(opts, :item)
    details = Keyword.get_values(opts, :item_detail)

    Enum.all?(items ++ details, &String.contains?(&1, "=")) and
      Enum.all?(details, fn detail ->
        {id, _} = pair(detail)
        Enum.any?(items, fn item -> elem(pair(item), 0) == id end)
      end)
  end

  defp card_body(opts) do
    if opts[:body_file] do
      with {:ok, %{size: size}} when size <= 20_000 <- File.stat(opts[:body_file]),
           do: File.read(opts[:body_file])
    else
      {:ok, opts[:text]}
    end
  end

  def parse(args, defaults \\ [])
  def parse(["answer" | args], defaults), do: Foreman.AnswerCLI.parse(args, defaults)

  def parse(args, defaults) do
    {opts, args, invalid} = OptionParser.parse(args, strict: @switches)

    invalid =
      if Enum.all?(Keyword.get_values(opts, :option_detail), &String.contains?(&1, "=")) and
           valid_items?(opts),
         do: invalid,
         else: [option_detail: :invalid]

    {kind, args} =
      case args do
        ["epic" | rest] -> {"epic", rest}
        rest -> {"ticket", rest}
      end

    session = opts[:session]
    build_name = opts[:name]

    case {invalid, args} do
      {[], ["note", text]} when opts != [] ->
        identity = request_identity(opts, defaults)

        if opts[:all_coordinators] and identity["actor"] == "claude" and
             Foreman.Requests.Decision.text?(identity["session"]) and
             Foreman.Requests.Decision.text?(text) do
          {:ok,
           %{
             request:
               Map.merge(identity, %{
                 "action" => "coordinator_note",
                 "text" => text,
                 "transient" => true
               }),
             json: opts[:json] || false
           }}
        else
          {:error,
           "Use FOREMAN_ACTOR=claude and FOREMAN_SESSION=<name> with note --all-coordinators <text>."}
        end

      {[], ["session", "report"]} ->
        request =
          request_identity(opts, defaults)
          |> Map.merge(%{
            "action" => "session_report",
            "state" => opts[:state],
            "kind" => opts[:kind],
            "seq" => opts[:seq],
            "started_at" => opts[:started_at],
            "transient" => true
          })

        if Foreman.SessionReport.valid?(request) do
          {:ok, %{request: request, json: opts[:json] || false}}
        else
          {:error,
           "session report requires a registered session name, --state working|idle|waiting, --seq <non-negative integer>, and --kind question|permission|usage_limit only for waiting"}
        end

      {[], ["session", "register"]} ->
        request =
          Map.new(Keyword.take(opts, [:name, :pane, :workdir, :harness, :parent]), fn {k, v} ->
            {to_string(k), v}
          end)
          |> Map.put_new_lazy("pane", fn -> tmux_pane(defaults) end)

        if Foreman.SessionRegistry.valid?(request) do
          {:ok,
           %{
             request: Map.merge(request, %{"action" => "session_register", "transient" => true}),
             json: opts[:json] || false
           }}
        else
          {:error,
           "session register requires --name <name> --workdir <absolute-path> --harness claude|pi, and --pane <%id> outside tmux"}
        end

      {[], ["session", "capture"]} ->
        session_capture(opts, defaults)

      {[], ["ask", "update", id]} when kind == "ticket" ->
        fields =
          for {flag, field} <- [
                question: "question",
                text: "text",
                option: "options",
                option_detail: "option_details",
                recommendation: "recommendation",
                doc: "docs"
              ],
              Keyword.has_key?(opts, flag),
              do: field

        facts = ask_facts("decision", opts, defaults[:cwd] || File.cwd!()) |> Map.take(fields)

        request =
          request_identity(opts, defaults)
          |> Map.merge(%{"action" => "ask_update", "id" => id, "facts" => facts})

        {:ok, %{request: request, json: opts[:json] || false}}

      {[], ["ask", request_kind, id]} when kind == "ticket" ->
        request =
          request_identity(opts, defaults)
          |> Map.merge(%{
            "action" => "ask",
            "kind" => "ticket",
            "id" => id,
            "request_kind" => request_kind,
            "facts" => ask_facts(request_kind, opts, defaults[:cwd] || File.cwd!())
          })
          |> Map.merge(tmux_identity(defaults))
          # A waiting ask replayed after an outage would outlive the session's resume
          # (clears are never spooled), so it is not queued either.
          |> Map.put("transient", request_kind == "session_waiting")

        {:ok, %{request: request, json: opts[:json] || false}}

      {[], ["send", target, text]} when kind == "ticket" ->
        timeout = Keyword.get(opts, :timeout, Foreman.SessionSends.default_timeout())

        if target != "" and String.trim(text) != "" and
             timeout in 1..Foreman.SessionSends.max_timeout() do
          request =
            request_identity(opts, defaults)
            |> Map.merge(%{
              "action" => "send",
              "target" => target,
              "text" => text,
              "timeout" => timeout,
              "wait" => opts[:wait] == true
            })
            |> Map.merge(tmux_identity(defaults))

          {:ok, %{request: request, json: opts[:json] || false}}
        else
          {:error,
           "usage: foreman send <session> <text> [--timeout <1-#{Foreman.SessionSends.max_timeout()}>] [--wait]"}
        end

      {[], ["card-reply", id]} when kind == "ticket" ->
        with true <- is_binary(opts[:text]) != is_binary(opts[:body_file]),
             {:ok, body} <- card_body(opts),
             true <-
               is_binary(body) and String.valid?(body) and byte_size(body) <= 20_000 and
                 String.trim(body) != "" and not String.contains?(body, <<0>>),
             {:ok, _} <- Ecto.UUID.cast(id) do
          request =
            request_identity(opts, defaults)
            |> Map.merge(%{"action" => "card_reply", "id" => id, "body" => body})

          {:ok, %{request: request, json: opts[:json] || false}}
        else
          _ ->
            {:error,
             "usage: foreman card-reply <request-id> (--text <text> | --body-file <markdown>)"}
        end

      {[], ["withdraw", id]} when kind == "ticket" ->
        if Foreman.Requests.Decision.text?(opts[:reason]) do
          request =
            request_identity(opts, defaults)
            |> Map.merge(%{"action" => "withdraw", "id" => id, "reason" => opts[:reason]})

          {:ok, %{request: request, json: opts[:json] || false}}
        else
          {:error, :usage}
        end

      {[], ["wait" | ids]} when kind == "ticket" and ids != [] ->
        timeout = Keyword.get(opts, :timeout, 300)

        if timeout >= 0 and (opts[:any] == true or length(ids) == 1) do
          target = if opts[:any], do: %{"ids" => Enum.uniq(ids)}, else: %{"id" => hd(ids)}

          {:ok,
           %{request: Map.merge(target, %{"action" => "wait", "timeout" => timeout}), json: true}}
        else
          {:error, :usage}
        end

      {[], ["dispatch" | _]}
      when (not is_binary(session) or session == "") and
             (not is_binary(build_name) or build_name == "") ->
        {:error, "dispatch requires --name <build-name> (or the older --session <build-name>)"}

      {[], [verb | rest]} ->
        event = if(kind == "epic", do: @epic, else: @ticket)[verb]
        read_or_link = kind == "ticket" and verb in ~w(show ls attach detach)

        valid_args =
          (verb == "ls" and rest == []) or length(rest) == 1 or
            (verb in ~w(progress changes) and length(rest) == 2)

        if (event || read_or_link) && valid_args do
          id = List.first(rest)

          id =
            if kind == "epic" and verb == "create" and not String.starts_with?(id, "draft:"),
              do: "draft:" <> id,
              else: id

          payload =
            Map.new(
              Keyword.take(opts, [
                :window,
                :coordinator,
                :harness,
                :model,
                :workdir,
                :branch,
                :base,
                :brief,
                :report,
                :path,
                :sha,
                :title,
                :beads_epic_id,
                :name,
                :pi_session
              ]),
              fn {k, v} -> {to_string(k), v} end
            )

          payload = if opts[:spec], do: Map.put(payload, "spec_link", opts[:spec]), else: payload

          # The dispatching coordinator owns close-out. pi-window runs in its pane, so
          # without --coordinator the board resolves the registered session in TMUX_PANE.
          pane = tmux_pane(defaults)

          payload =
            if verb == "dispatch" and is_nil(opts[:coordinator]) and is_binary(pane) and
                 pane != "",
               do: Map.put(payload, "coordinator_pane", pane),
               else: payload

          payload =
            if opts[:design], do: Map.put(payload, "design_link", opts[:design]), else: payload

          payload =
            if length(rest) == 2, do: Map.put(payload, "body", List.last(rest)), else: payload

          request = %{
            "action" => if(event, do: "event", else: verb),
            "kind" => kind,
            "event" => event,
            "id" => id,
            "payload" => payload,
            "actor" =>
              opts[:actor] || defaults[:actor] || System.get_env("FOREMAN_ACTOR", "user"),
            "session" =>
              opts[:session] || defaults[:session] || System.get_env("FOREMAN_SESSION"),
            "project" => opts[:project] || opts[:repo],
            "cwd" => defaults[:cwd] || File.cwd!(),
            "epic" => opts[:epic],
            "epic_project" => opts[:epic_project],
            "stage" => opts[:stage]
          }

          request =
            if verb == "dispatch", do: Map.merge(request, tmux_identity(defaults)), else: request

          {:ok, %{request: request, json: opts[:json] || false}}
        else
          {:error, :usage}
        end

      _ ->
        {:error, :usage}
    end
  end
end
