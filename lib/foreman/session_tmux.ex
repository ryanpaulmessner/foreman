defmodule Foreman.SessionTmux do
  @moduledoc "Dedicated-server adapter. Parking closes only an identified, unattached session pane."

  def respawn_coordinator(session, mode, pane, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, command} <- coordinator_wrapper(session, mode, opts),
         {:ok, _} <-
           cmd(["set-option", "-w", "-t", session.window, "@foreman-state", "starting"], opts),
         {:ok, _} <-
           cmd(["set-option", "-w", "-t", session.window, "automatic-rename", "off"], opts),
         {:ok, _} <- cmd(["respawn-pane", "-k", "-t", pane, "-c", session.workdir, command], opts),
         {:ok, _} <-
           cmd(
             ["set-option", "-w", "-t", session.window, "@foreman-session", session.session_id],
             opts
           ) do
      :ok
    else
      {:error, {:tmux, _}} -> {:error, :tmux_unavailable}
      error -> error
    end
  end

  def coordinator_pane(request, opts \\ [])

  def coordinator_pane(%{"socket" => expected, "pane" => pane}, opts) do
    with true <- is_binary(pane) and Regex.match?(~r/\A%\d+\z/, pane),
         {:ok, output} <-
           cmd(
             [
               "display-message",
               "-p",
               "-t",
               pane,
               ~S(#{socket_path}|#{session_name}|#{window_name}|#{window_id})
             ],
             opts
           ),
         [^expected, "coordinator", _name, window] <- String.split(String.trim(output), "|") do
      {:ok, window}
    else
      _ -> {:error, :invalid_coordinator_pane}
    end
  end

  def coordinator_pane(_, _), do: {:error, :invalid_coordinator_pane}

  def coordinator_wrapper(session, mode, opts \\ []) do
    with :ok <- validate(session),
         executable when is_binary(executable) <-
           System.find_executable(Keyword.get(opts, :executable, "claude")) do
      {:ok,
       wrapper(
         session,
         "/orient",
         opts |> Keyword.put(:executable, executable) |> Keyword.put(:resume, mode == :resume)
       )}
    else
      nil -> {:error, :claude_unavailable}
      error -> error
    end
  end

  def focus(session, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, %{window: window}} <- observe(session, opts) do
      case Foreman.SessionFocus.show(window, &cmd(&1, opts), opts) do
        {:error, :no_client} -> {:ok, :no_client}
        result -> result
      end
    else
      {:ok, :window_gone} -> {:error, :window_gone}
      error -> error
    end
  end

  def external_target(window, opts \\ []) do
    format =
      Enum.join(
        [
          ~S(#{session_name}),
          ~S(#{window_name}),
          ~S(#{window_id}),
          ~S(#{pane_id}),
          ~S(#{pane_pid}),
          ~S(#{pane_active})
        ],
        "\t"
      )

    with true <- is_binary(window) and window != "",
         {:ok, output} <- external_cmd(["list-panes", "-a", "-F", format], opts),
         [[project, _name, wid, pane, pid, _active]] <-
           output
           |> String.split("\n", trim: true)
           |> Enum.map(&String.split(&1, "\t"))
           |> Enum.filter(fn
             [_, name, wid, pane, _, active] ->
               window == pane or (active == "1" and window in [name, wid])

             _ ->
               false
           end),
         {:ok, content} <- external_cmd(["capture-pane", "-p", "-J", "-t", pane], opts) do
      {:ok,
       %{
         "target" => "external",
         "window" => if(window == pane, do: pane, else: wid),
         "pane" => pane,
         "pid" => pid,
         "snapshot" => digest(content),
         "attach" => "tmux attach -t " <> quote_arg(project <> ":" <> wid)
       }}
    else
      {:error, :tmux_unavailable} = error -> error
      _ -> {:error, :invalid_window}
    end
  end

  def continue_external(facts, opts \\ []) do
    check = fn ->
      with {:ok, current} <- external_target(facts["window"], opts),
           true <-
             Map.take(current, ~w(pane pid snapshot)) == Map.take(facts, ~w(pane pid snapshot)) do
        :ok
      else
        _ -> {:error, :invalid_window}
      end
    end

    with :ok <- Foreman.Preview.allow_external_write(),
         :ok <-
           guarded_line(
             external_socket(opts),
             facts["pane"],
             Keyword.get(opts, :harness, "claude"),
             "continue",
             &external_cmd(&1, opts),
             Keyword.put(opts, :before_type, check)
           ) do
      :ok
    else
      _ -> {:error, :invalid_window}
    end
  end

  @doc """
  Shows a board-launched session's pane in the most recently active attached client:
  switch-client to a pane target changes session, window and pane together.
  """
  def open_session(session, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- session_pane(session, opts),
         do: Foreman.SessionFocus.show(pane, &cmd(&1, opts), opts)
  end

  def open_external(facts, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, current} <- external_pane(facts, opts),
         do: Foreman.SessionFocus.show(current["pane"], &external_cmd(&1, opts), opts)
  end

  @doc "Answers a question prompt that is still on screen; otherwise `{:error, :prompt_changed}`."
  def answer_session(session, question, choice, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- session_pane(session, opts),
         do:
           Foreman.PaneTyper.with_lock(socket(opts), pane, fn ->
             answer(pane, question, choice, &cmd(&1, opts), opts)
           end)
  end

  def answer_external(facts, question, choice, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, current} <- external_pane(facts, opts) do
      if Map.take(current, ~w(pane pid)) == Map.take(facts, ~w(pane pid)),
        do:
          Foreman.PaneTyper.with_lock(external_socket(opts), facts["pane"], fn ->
            answer(facts["pane"], question, choice, &external_cmd(&1, opts), opts)
          end),
        else: {:error, :prompt_changed}
    end
  end

  @doc "Types a reply into a session's empty, idle chat prompt; otherwise `{:error, :prompt_busy}`."
  def reply_session(session, text, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- session_pane(session, opts),
         do: reply(socket(opts), pane, text, &cmd(&1, opts), opts, &prompt_idle/2)
  end

  def reply_external(facts, text, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, current} <- external_pane(facts, opts) do
      if Map.take(current, ~w(pane pid)) == Map.take(facts, ~w(pane pid)) do
        check = if opts[:harness] == "pi", do: &pi_prompt/2, else: &prompt_idle/2
        reply(external_socket(opts), facts["pane"], text, &external_cmd(&1, opts), opts, check)
      else
        {:error, :window_gone}
      end
    end
  end

  @doc """
  Whether `source`'s pane shows an idle, empty prompt, read-only: the same check
  `reply_source/3` makes before it types. `:ok` or `{:error, reason}`.
  """
  def prompt_ready(source, opts \\ []) do
    run = if source.server == :board, do: &cmd(&1, opts), else: &external_cmd(&1, opts)

    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- Foreman.RequestSource.pane(source, opts) do
      if Map.has_key?(source, :agent_session_id) do
        if source_idle?(source) and Foreman.PaneTyper.empty?(pane, source.harness, run),
          do: :ok,
          else: {:error, :prompt_busy}
      else
        case source.harness do
          "claude" -> prompt_idle(pane, run)
          "pi" -> pi_prompt(pane, run)
          _ -> {:error, :prompt_busy}
        end
      end
    end
  end

  def reply_source(source, text, opts \\ []) do
    case type_source_result(source, text, opts) do
      {:error, _} = error -> error
      result -> Foreman.PaneTyper.legacy_result(result, opts)
    end
  end

  @doc "Run a durable claim while no board caller is typing into this source's pane."
  def with_source_lock(source, fun, opts \\ []) do
    with {:ok, pane} <- Foreman.RequestSource.pane(source, opts) do
      socket = if source.server == :board, do: socket(opts), else: external_socket(opts)
      Foreman.PaneTyper.with_lock(socket, pane, fun)
    else
      _ -> :refused
    end
  end

  @doc "The queue's four-result typing boundary, with the same source checks as replies."
  def type_source(source, text, opts \\ []) do
    case type_source_result(source, text, opts) do
      {:error, _} -> :refused
      result -> result
    end
  end

  defp type_source_result(source, text, opts) do
    run = if source.server == :board, do: &cmd(&1, opts), else: &external_cmd(&1, opts)

    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- Foreman.RequestSource.pane(source, opts),
         {:ok, text} <- Foreman.ChatPrompt.typed(text) do
      socket = if source.server == :board, do: socket(opts), else: external_socket(opts)

      Foreman.PaneTyper.type(
        socket,
        pane,
        source.harness,
        text,
        run,
        source_checks(opts, source, pane, run)
      )
    end
  end

  defp source_idle?(%{agent_session_id: id} = source) do
    case Foreman.AgentSessions.get(id) do
      %{state: state, ended_at: nil} = row when state in ["idle", "waiting.question"] ->
        current = Foreman.RequestSource.source(row)

        Map.take(current, [:target, :server, :harness]) ==
          Map.take(source, [:target, :server, :harness])

      _ ->
        false
    end
  end

  defp source_idle?(_), do: false

  defp source_checks(opts, source, pane, run) do
    opts = Keyword.put(opts, :idle?, fn -> source_idle?(source) end)

    if source.harness == "pi",
      do: Keyword.put(opts, :before_type, fn -> pi_identity(pane, run) end),
      else: opts
  end

  defp pi_identity(pane, run) do
    with {:ok, identity} <-
           tmux(run, [
             "display-message",
             "-p",
             "-t",
             pane,
             "\#{pane_current_command}\t\#{pane_start_command}"
           ]),
         [command, start] <- String.split(String.trim(identity), "\t", parts: 2),
         true <- command in ["node", "pi"] and Regex.match?(~r/(?:^|\s)pi(?:\s|$)/, start) do
      :ok
    else
      _ -> {:error, :prompt_busy}
    end
  end

  defp pi_prompt(pane, run) do
    with :ok <- pi_identity(pane, run),
         {:ok, screen} <- tmux(run, ["capture-pane", "-p", "-J", "-t", pane]),
         true <- empty_pi_editor?(screen) do
      :ok
    else
      _ -> {:error, :prompt_busy}
    end
  end

  defp empty_pi_editor?(screen) do
    lines = screen |> String.trim_trailing() |> String.split("\n") |> Enum.reverse()
    not_rule? = &(not Regex.match?(~r/\A─{3,}/u, &1))

    with {footer, [_bottom | rest]} <- Enum.split_while(lines, not_rule?),
         true <- length(footer) <= 4,
         {input, [_top | _]} <- Enum.split_while(rest, not_rule?) do
      input != [] and Enum.all?(input, &(String.trim(&1) == ""))
    else
      _ -> false
    end
  end

  # `tag_typing: true` marks a failure after the prompt check passed as
  # `{:error, {:typing, reason}}`: the text may be in the pane (queued notes, fm-9mm.23).
  defp reply(socket, pane, text, run, opts, check) do
    case opts[:guarded_source] do
      nil ->
        Foreman.PaneTyper.with_lock(socket, pane, fn ->
          type_reply(pane, text, run, opts, check)
        end)

      source ->
        with {:ok, text} <- Foreman.ChatPrompt.typed(text) do
          guarded_line(
            socket,
            pane,
            source.harness,
            text,
            run,
            source_checks(opts, source, pane, run)
          )
        end
    end
  end

  defp type_reply(pane, text, run, opts, check) do
    with {:ok, [{:literal, text}, :enter]} <- Foreman.ChatPrompt.keys(text),
         :ok <- check.(pane, run) do
      case {type_keys(pane, text, run, opts), Keyword.get(opts, :tag_typing, false)} do
        {{:error, reason}, true} -> {:error, {:typing, reason}}
        {result, _} -> result
      end
    end
  end

  defp guarded_line(socket, pane, harness, text, run, opts) do
    Foreman.PaneTyper.type(socket, pane, harness, text, run, opts)
    |> Foreman.PaneTyper.legacy_result(opts)
  end

  defp type_keys(pane, text, run, opts) do
    with {:ok, _} <- tmux(run, ["send-keys", "-t", pane, "-l", "--", text]) do
      # Claude reads typed text and Enter on separate renders; never coalesce them.
      Process.sleep(Keyword.get(opts, :key_delay, 150))
      with {:ok, _} <- tmux(run, ["send-keys", "-t", pane, "Enter"]), do: :ok
    end
  end

  defp external_pane(facts, opts) do
    case external_target(facts["window"], opts) do
      {:ok, current} -> {:ok, current}
      _ -> {:error, :window_gone}
    end
  end

  def session_pane(session, opts \\ []) do
    with {:ok, %{window: window}} when window == session.window <- observe(session, opts),
         {:ok, identity} <-
           cmd(["display-message", "-p", "-t", window, ~S(#{@foreman-session} #{pane_id})], opts),
         [id, pane] when id == session.session_id <- String.split(String.trim(identity), " ") do
      {:ok, pane}
    else
      {:error, :tmux_unavailable} -> {:error, :tmux_unavailable}
      _ -> {:error, :window_gone}
    end
  end

  defp answer(pane, question, choice, run, opts) do
    with {:ok, keys} <- Foreman.QuestionPrompt.keys(question, choice),
         :ok <- prompt_shown(pane, question, run) do
      keys
      |> Enum.with_index()
      |> Enum.reduce_while(:ok, fn {key, index}, :ok ->
        # Claude reads each keystroke batch on its own render; never coalesce them.
        if index > 0, do: Process.sleep(Keyword.get(opts, :key_delay, 150))

        case send_key(pane, key, question, run, opts) do
          :ok -> {:cont, :ok}
          error -> {:halt, error}
        end
      end)
    end
  end

  defp prompt_idle(pane, run) do
    with {:ok, screen} <- tmux(run, ["capture-pane", "-p", "-J", "-t", pane]) do
      if Foreman.ChatPrompt.idle?(screen), do: :ok, else: {:error, :prompt_busy}
    end
  end

  defp prompt_shown(pane, question, run) do
    with {:ok, screen} <- tmux(run, ["capture-pane", "-p", "-J", "-t", pane]) do
      if Foreman.QuestionPrompt.shown?(screen, question),
        do: :ok,
        else: {:error, :prompt_changed}
    end
  end

  defp send_key(pane, {:literal, text}, _, run, _),
    do: with({:ok, _} <- tmux(run, ["send-keys", "-t", pane, "-l", "--", text]), do: :ok)

  defp send_key(pane, :enter, _, run, _),
    do: with({:ok, _} <- tmux(run, ["send-keys", "-t", pane, "Enter"]), do: :ok)

  # The free-text row must hold the pointer before any text is typed, or the
  # text's digits would pick options.
  defp send_key(pane, :focus, question, run, opts) do
    # Bounded: the caller holds the project lock that hooks also take.
    Enum.reduce_while(1..6, {:error, :prompt_changed}, fn attempt, _ ->
      if attempt > 1, do: Process.sleep(Keyword.get(opts, :key_delay, 150))

      case tmux(run, ["capture-pane", "-p", "-J", "-t", pane]) do
        {:ok, screen} ->
          if Foreman.QuestionPrompt.other_focused?(screen, question),
            do: {:halt, :ok},
            else: {:cont, {:error, :prompt_changed}}

        error ->
          {:halt, error}
      end
    end)
  end

  defp tmux(run, args) do
    case run.(args) do
      {:ok, output} -> {:ok, output}
      _ -> {:error, :tmux_unavailable}
    end
  end

  defp digest(content), do: :crypto.hash(:sha256, content) |> Base.encode16()

  defp external_socket(opts),
    do:
      Keyword.get(opts, :socket, Application.get_env(:foreman, :external_tmux_socket, "default"))

  defp external_cmd(args, opts) do
    prefix = ["-N", "-L", external_socket(opts)]

    case runner(opts).("tmux", prefix ++ args, stderr_to_stdout: true) do
      {out, 0} -> {:ok, out}
      _ -> {:error, :tmux_unavailable}
    end
  rescue
    ErlangError -> {:error, :tmux_unavailable}
  end

  def continue_session(session, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         {:ok, pane} <- continue_pane(session, opts),
         check = fn ->
           if continue_pane(session, opts) == {:ok, pane},
             do: :ok,
             else: {:error, :invalid_window}
         end,
         :ok <-
           guarded_line(
             socket(opts),
             pane,
             "claude",
             "continue",
             &cmd(&1, opts),
             Keyword.put(opts, :before_type, check)
           ) do
      :ok
    else
      _ -> {:error, :invalid_window}
    end
  end

  defp continue_pane(session, opts) do
    with {:ok, %{window: window, state: :running}} when window == session.window <-
           observe(session, opts),
         {:ok, identity} <-
           cmd(
             ["display-message", "-p", "-t", session.window, ~S(#{@foreman-session} #{pane_id})],
             opts
           ),
         [id, pane] when id == session.session_id <- String.split(String.trim(identity), " ") do
      {:ok, pane}
    else
      _ -> {:error, :invalid_window}
    end
  end

  def launch(session, prompt, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         :ok <- validate(session),
         {:ok, windows} <- windows(opts) do
      case Enum.find(windows, &matches?(&1, session)) do
        nil ->
          create(session, prompt, windows, opts)

        window ->
          case Foreman.SessionFocus.show(window.window, &cmd(&1, opts), opts) do
            :ok ->
              {:ok, window.window}

            {:error, :no_client} ->
              with {:ok, _} <- cmd(["select-window", "-t", window.window], opts),
                   do: {:ok, window.window}

            error ->
              error
          end
      end
    end
  end

  def resume(session, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         :ok <- validate(session),
         {:ok, windows} <- windows(opts) do
      create(session, nil, windows, Keyword.put(opts, :resume, true))
    end
  end

  def observe(session, opts \\ []) do
    with {:ok, windows} <- windows(opts) do
      case Enum.find(windows, &matches?(&1, session)) do
        nil -> {:ok, :window_gone}
        w -> {:ok, Map.take(w, [:window, :state, :activity, :title, :command, :pane])}
      end
    end
  end

  # The guard and kill run in one tmux command queue, not a shell check/kill race.
  # An unknown identity or attached client fails closed.
  def park(session, opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write(),
         true <- is_binary(session.window) and Regex.match?(~r/\A@\d+\z/, session.window),
         {:ok, pane} <- parking_pane(session, opts),
         :ok <-
           Foreman.SessionPane.close(
             %{socket: socket(opts), pane: pane, board: true},
             Keyword.put(opts, :park_guard, {session.window, session.session_id})
           ) do
      :ok
    else
      _ -> {:error, :parking_refused}
    end
  end

  # Never fall back to the active pane in a shared window. Older windows without a
  # recorded pane can be closed only when they contain exactly one pane.
  defp parking_pane(session, opts) do
    with {:ok, output} <- cmd(["list-panes", "-t", session.window, "-F", ~S(#{pane_id})], opts) do
      panes = String.split(output)

      case {opts[:pane], panes} do
        {nil, [pane]} ->
          {:ok, pane}

        {pane, panes} when is_binary(pane) ->
          if pane in panes, do: {:ok, pane}, else: {:error, :parking_refused}

        _ ->
          {:error, :parking_refused}
      end
    end
  end

  def attached?(session, opts \\ []) do
    with {:ok, output} <-
           cmd(
             ["display-message", "-p", "-t", session.window, ~S(#{window_active_clients})],
             opts
           ),
         {count, ""} <- Integer.parse(String.trim(output)) do
      {:ok, count > 0}
    else
      _ -> {:error, :tmux_unavailable}
    end
  end

  def attach_command(session, _opts \\ []) do
    "tmux attach -t #{quote_arg(tmux_project(session) <> ":" <> (Map.get(session, :window) || session.ticket))}"
  end

  defp create(s, prompt, windows, opts) do
    case System.find_executable(Keyword.get(opts, :executable, "claude")) do
      nil -> {:error, :claude_unavailable}
      executable -> open_window(s, prompt, windows, Keyword.put(opts, :executable, executable))
    end
  end

  defp open_window(s, prompt, windows, opts) do
    command = wrapper(s, prompt, opts)

    args =
      if Enum.any?(windows, &(&1.project == tmux_project(s))),
        do: ["new-window", "-t", "=" <> tmux_project(s) <> ":", "-n", s.ticket],
        else: ["new-session", "-E", "-d", "-s", tmux_project(s), "-n", s.ticket]

    with {:ok, output} <-
           cmd(args ++ ["-P", "-F", ~S(#{window_id}), "-c", s.workdir, command], opts) do
      window = String.trim(output)

      if Regex.match?(~r/\A@\d+\z/, window) do
        with {:ok, _} <-
               cmd(["set-option", "-w", "-t", window, "@foreman-session", s.session_id], opts),
             do: {:ok, window}
      else
        {:error, :tmux_unavailable}
      end
    end
  end

  defp wrapper(s, prompt, opts) do
    tmux = "tmux -L " <> quote_arg(socket(opts))
    claude = Keyword.get(opts, :executable, "claude")

    model_args = if opts[:model], do: ["--model", opts[:model]], else: []

    args =
      if Keyword.get(opts, :resume, false),
        do: [
          claude,
          "--resume",
          s.session_id,
          "--settings",
          Jason.encode!(Foreman.SessionHooks.settings(s, opts))
        ],
        else: [
          claude,
          "--session-id",
          s.session_id,
          "--settings",
          Jason.encode!(Foreman.SessionHooks.settings(s, opts)),
          prompt
        ]

    args = [hd(args)] ++ model_args ++ tl(args)

    # A resume that delivers a note or an answer starts with it (spec R8, R9).
    args =
      cond do
        Keyword.get(opts, :resume, false) and is_binary(opts[:prompt]) ->
          args ++ [opts[:prompt]]

        Foreman.Sessions.coordinator?(s) and Keyword.get(opts, :resume, false) ->
          args ++ ["/orient"]

        true ->
          args
      end

    # Match a normal tmux window's interactive login startup, then remove service
    # settings even if a local shell startup file reintroduces them.
    scrub =
      "for name in $(env | cut -d= -f1); do " <>
        "case \"$name\" in RELEASE_*|PHX_*|FOREMAN_DATABASE_URL|SECRET_KEY_BASE) unset \"$name\";; esac; done; "

    # All variable text becomes a single shell argument, including multiline prompts.
    command =
      scrub <>
        "export FOREMAN_SESSION=#{quote_arg(s.ticket)}; " <>
        "#{tmux} set-option -w -t \"$TMUX_PANE\" @foreman-session #{quote_arg(s.session_id)}; " <>
        "#{tmux} set-option -w -t \"$TMUX_PANE\" automatic-rename off; " <>
        "#{tmux} set-option -w -t \"$TMUX_PANE\" @foreman-state running; " <>
        Enum.map_join(
          args,
          " ",
          &quote_arg/1
        ) <>
        "; foreman session capture; #{tmux} set-option -w -t \"$TMUX_PANE\" @foreman-state ended; exec \"$SHELL\" -l"

    "exec \"$SHELL\" -ilc " <> quote_arg(command)
  end

  defp windows(opts), do: Keyword.get_lazy(opts, :windows, fn -> list(opts) end)

  @doc "One board-server window listing, reusable throughout a monitor tick."
  def list(opts \\ []) do
    format =
      ~S(#{session_name}\t#{window_name}\t#{window_id}\t#{@foreman-state}\t#{pane_dead}\t#{@foreman-session}\t#{window_activity}\t#{pane_title}\t#{pane_current_command}\t#{pane_id}\t#{start_time})

    format = String.replace(format, "\\t", "\t")

    case cmd(["list-windows", "-a", "-F", format], opts) do
      {:ok, output} ->
        rows =
          for line <- String.split(output, "\n", trim: true),
              # Six fields come from listings without the activity time.
              [project, ticket, window, state, dead, identity | activity] <- [
                String.split(line, "\t")
              ],
              length(activity) in [0, 1, 4, 5],
              do: %{
                project: project,
                ticket: ticket,
                identity: identity,
                window: window,
                activity: List.first(activity),
                title: Enum.at(activity, 1, ""),
                command: Enum.at(activity, 2, ""),
                pane: Enum.at(activity, 3),
                server_started: Foreman.SessionTargets.start_time(Enum.at(activity, 4, "")),
                state:
                  cond do
                    dead == "1" or state == "ended" -> :ended
                    state == "running" -> :running
                    true -> :starting
                  end
              }

        if length(rows) == length(String.split(output, "\n", trim: true)),
          do: {:ok, rows},
          else: {:error, :tmux_unavailable}

      {:error, {:tmux, output}} ->
        if String.contains?(output, [
             "no server running",
             "No such file or directory",
             "no current target"
           ]),
           do: {:ok, []},
           else: {:error, :tmux_unavailable}

      error ->
        error
    end
  end

  defp matches?(window, session) do
    target = Map.get(session, :window)

    window.project == tmux_project(session) and
      if(target, do: window.window == target, else: window.ticket == session.ticket) and
      window.identity == session.session_id
  end

  # `board.tmux_session` in foreman.toml puts every launched session in one tmux
  # session (one window each); without it, coordinators go to "coordinator" and
  # other launches to a tmux session named after their project.
  defp tmux_project(s) do
    case configured_tmux_session() do
      name when is_binary(name) -> name
      _ -> if(Foreman.Sessions.coordinator?(s), do: "coordinator", else: s.project)
    end
  end

  @doc "The one tmux session every launched session goes to (`board.tmux_session`), or nil."
  def configured_tmux_session do
    Application.get_env(:foreman, :tmux_session) || board_tmux_session()
  end

  defp board_tmux_session do
    case Foreman.RuntimeState.config() do
      %{config: %{"board" => %{"tmux_session" => name}}} -> name
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp validate(s) do
    if Regex.match?(~r/\A[a-zA-Z0-9_-]+\z/, s.project) and
         Regex.match?(~r/\A[a-zA-Z0-9_.:-]+\z/, s.ticket) and File.dir?(s.workdir),
       do: :ok,
       else: {:error, :invalid_launch_target}
  end

  defp socket(opts),
    do:
      Keyword.get(opts, :socket, Application.get_env(:foreman, :planning_tmux_socket, "foreman"))

  defp quote_arg(value), do: "'" <> String.replace(value, "'", "'\\''") <> "'"

  # Tests pass a stub with System.cmd/3's shape; production always runs tmux.
  defp runner(opts), do: Keyword.get(opts, :runner, &System.cmd/3)

  defp cmd(args, opts) do
    case runner(opts).("tmux", ["-u", "-N", "-L", socket(opts), "-f", "/dev/null"] ++ args,
           stderr_to_stdout: true,
           # tmux otherwise takes PATH from this client, overriding the clean
           # server/session environment. Never send the web service environment.
           env: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
         ) do
      {out, 0} -> {:ok, out}
      {out, _} -> {:error, {:tmux, out}}
    end
  rescue
    ErlangError -> {:error, :tmux_unavailable}
  end
end
