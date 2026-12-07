defmodule ForemanWeb.SessionsLive do
  use ForemanWeb, :live_view
  alias Foreman.{AgentSession, AgentSessions, Repo}
  alias ForemanWeb.{SessionState, SessionTree, SessionGrid}
  alias Foreman.{GridReader, GridOutput, PaneCapture}
  import Ecto.Query

  def mount(_, _, socket) do
    if connected?(socket) do
      Foreman.Events.subscribe()
      send(self(), :check_connection)
    end

    {:ok,
     socket
     |> assign(
       connection: :connecting,
       sessions_view: :tree,
       grid_reader: :off,
       check_timer: nil,
       check_token: nil,
       page_visible: true,
       visible_ids: MapSet.new(),
       grid_read_at: %{},
       grid_hashes: %{},
       grid_rows: %{},
       updated_at: DateTime.utc_now(),
       disclosures: %{},
       waiting_builds: nil,
       ended: :collapsed,
       waiting: :collapsed,
       note: :collapsed,
       result: nil,
       note_results: nil,
       note_form: note_form(),
       repos: Foreman.RuntimeState.repos()
     )
     |> stream_configure(:grid_items, dom_id: &"grid-item-#{&1.id}")
     |> stream_configure(:rows, dom_id: &"tree-row-#{&1.id}")
     |> stream_configure(:waiting_rows, dom_id: &"waiting-#{&1.id}")
     |> stream_configure(:done_rows, dom_id: &"done-#{&1.id}")
     |> stream_configure(:pinned_rows, dom_id: &"pinned-row-#{&1.id}")
     |> stream_configure(:snoozed_rows, dom_id: &"snoozed-row-#{&1.id}")
     |> refresh()}
  end

  # `?note=<ids>` keeps a note to all's result list (its queue message ids) over a reload.
  def handle_params(params, _, socket),
    do: {:noreply, assign(socket, :note_results, note_results(params["note"]))}

  def handle_info({:notification, :foreman_events, _}, socket), do: {:noreply, refresh(socket)}

  def handle_info({:check_connection, token}, %{assigns: %{check_token: token}} = socket),
    do: handle_info(:check_connection, socket)

  def handle_info({:check_connection, _}, socket), do: {:noreply, socket}

  def handle_info(:check_connection, socket) do
    socket = cancel_check(socket)

    socket =
      if socket.assigns.sessions_view == :grid and
           length(AgentSessions.pinned()) != socket.assigns.pinned_count,
         do: refresh(socket),
         else: socket

    socket =
      cond do
        socket.assigns.sessions_view == :grid -> read_grid(socket)
        not socket.assigns.page_visible -> schedule_check(socket)
        true -> socket |> check_connection() |> schedule_check()
      end

    {:noreply, socket}
  end

  def handle_event("retry", _, socket) do
    if socket.assigns.sessions_view == :tree do
      {:noreply, check_connection(socket)}
    else
      {state, effects} = GridReader.step(socket.assigns.grid_reader, :retry, %{})
      {:noreply, socket |> assign(:grid_reader, state) |> reader_effects(effects)}
    end
  end

  def handle_event("sessions-view", %{"view" => view}, socket),
    do: change_view(socket, view, true)

  def handle_event("restore-sessions-view", %{"view" => view}, socket),
    do: change_view(socket, view, false)

  def handle_event("grid_visibility", %{"ids" => ids, "visible" => visible}, socket)
      when is_list(ids) and is_boolean(visible) do
    ids = ids |> Enum.filter(&Map.has_key?(socket.assigns.grid_rows, &1)) |> MapSet.new()
    {:noreply, socket |> assign(visible_ids: ids, page_visible: visible) |> reader_view()}
  end

  def handle_event("toggle-ended", _, socket),
    do: {:noreply, socket |> toggle(:ended) |> refresh()}

  def handle_event("toggle-waiting", _, socket),
    do: {:noreply, socket |> toggle(:waiting) |> refresh()}

  def handle_event("toggle-note", _, socket), do: {:noreply, toggle(socket, :note)}

  def handle_event("collapse", %{"id" => id}, socket) do
    if id in socket.assigns.coordinator_ids do
      current = Map.get(socket.assigns.disclosures, id, :expanded)
      {next, []} = Foreman.SessionDisclosure.step(current, :toggle, %{})

      {:noreply,
       socket
       |> assign(:disclosures, Map.put(socket.assigns.disclosures, id, next))
       |> refresh()
       |> push_event("save-collapse", %{id: id, collapsed: next == :collapsed})}
    else
      {:noreply, socket}
    end
  end

  def handle_event("restore-collapse", %{"ids" => ids}, socket) when is_list(ids) do
    disclosures =
      Enum.reduce(
        Enum.filter(ids, &(&1 in socket.assigns.coordinator_ids)),
        socket.assigns.disclosures,
        fn id, acc ->
          {next, []} = Foreman.SessionDisclosure.step(Map.get(acc, id, :expanded), :restore, %{})
          Map.put(acc, id, next)
        end
      )

    {:noreply, socket |> assign(:disclosures, disclosures) |> refresh()}
  end

  def handle_event(event, %{"id" => id}, socket) when event in ["pin", "unpin"] do
    result = if event == "pin", do: AgentSessions.pin(id), else: AgentSessions.unpin(id)

    case result do
      {:ok, _} ->
        {:noreply, refresh(socket)}

      {:error, _} ->
        {:noreply, assign(socket, :result, {:error, "Could not change the pin. Try again."})}
    end
  end

  def handle_event(event, %{"id" => id}, socket) when event in ["mark-seen", "mark-not-seen"] do
    result =
      if event == "mark-seen",
        do: AgentSessions.mark_seen(id),
        else: AgentSessions.mark_not_seen(id)

    case result do
      {:ok, _} ->
        {:noreply, refresh(socket)}

      {:error, _} ->
        {:noreply, assign(socket, :result, {:error, "Could not change the mark. Try again."})}
    end
  end

  def handle_event("snooze-session", %{"id" => id, "preset" => preset}, socket) do
    now = DateTime.utc_now()

    choice =
      Enum.find(Foreman.Snoozes.choices(now, ForemanWeb.SnoozeUI.timezone()), &(&1.key == preset))

    case choice && snooze_session(id, choice.until, now) do
      {:ok, _} ->
        {:noreply, socket |> assign(:result, nil) |> refresh()}

      _ ->
        {:noreply, socket |> assign(:result, {:error, "Not snoozed. Try again."}) |> refresh()}
    end
  end

  def handle_event("wake-session", %{"id" => id}, socket) do
    case Foreman.Snoozes.wake("session", id) do
      {:ok, _} -> {:noreply, refresh(socket)}
      _ -> {:noreply, socket |> assign(:result, {:error, "Not woken. Try again."}) |> refresh()}
    end
  end

  def handle_event("focus", %{"id" => id}, socket) do
    result =
      with false <- socket.assigns.connection == :tmux_error,
           %AgentSession{} = row <- AgentSessions.get(id),
           :ok <- Foreman.RequestSource.focus(Foreman.RequestSource.source(row), tmux_opts()) do
        {:success, "Brought #{row.name} to the front."}
      else
        {:error, :no_client} ->
          {:info, "No terminal is attached. Copy the attach command from Details."}

        _ ->
          {:error, "Could not focus the terminal. Open the session for details."}
      end

    {:noreply, assign(socket, :result, result)}
  end

  def handle_event("start-main", _, socket) do
    case Foreman.Sessions.launch_coordinator(:resume, tmux_opts()) do
      {:ok, _} ->
        {:noreply, refresh(socket)}

      {:error, reason} ->
        {:noreply, assign(socket, :result, {:error, Foreman.Sessions.error_message(reason)})}
    end
  end

  def handle_event("restart-check", %{"id" => id}, socket) do
    with %{id: batch_id, rows: rows} <- socket.assigns.restart_batch,
         %{checked: checked} <- Enum.find(rows, &(&1.session.id == id)),
         {:ok, _} <- Foreman.RestartBatches.check(batch_id, id, !checked) do
      {:noreply, refresh(socket)}
    else
      _ ->
        {:noreply,
         socket |> assign(:result, {:error, "Could not change the check."}) |> refresh()}
    end
  end

  def handle_event("restart-resume", _, socket) do
    with %{id: batch_id} <- socket.assigns.restart_batch,
         {:ok, _} <- Foreman.RestartBatches.resume(batch_id) do
      Foreman.RestartResume.poke()
      {:noreply, refresh(socket)}
    else
      _ -> {:noreply, refresh(socket)}
    end
  end

  def handle_event("restart-dismiss", _, socket) do
    with %{id: batch_id} <- socket.assigns.restart_batch,
         {:ok, _} <- Foreman.RestartBatches.dismiss(batch_id) do
      {:noreply, refresh(socket)}
    else
      _ -> {:noreply, refresh(socket)}
    end
  end

  # The form follows the box, so clearing it after Send is a change the browser receives.
  def handle_event("edit-note", %{"note" => %{"text" => text}}, socket),
    do: {:noreply, assign(socket, :note_form, note_form(text))}

  def handle_event("send-note", %{"note" => %{"text" => text}}, socket) do
    case Foreman.CoordinatorNote.send("claude", "board", text, tmux_opts()) do
      {:ok, %{targets: []}} ->
        {:noreply,
         assign(socket, note_form: note_form(), result: {:info, "No coordinators to send to."})}

      {:ok, %{targets: targets}} ->
        ids = Enum.map_join(targets, ",", & &1.note_id)

        {:noreply,
         socket
         |> assign(note_form: note_form(), result: nil)
         |> push_patch(to: ~p"/sessions?#{[note: ids]}")}

      {:error, _} ->
        {:noreply,
         assign(socket, note_form: note_form(text), result: {:error, "Enter a note to send."})}
    end
  end

  defp change_view(socket, view, save?) when view in ["tree", "grid"] do
    event = if view == "grid", do: :grid, else: :tree
    {next, []} = Foreman.SessionsView.step(socket.assigns.sessions_view, event, %{})

    socket =
      socket
      |> assign(sessions_view: next, visible_ids: MapSet.new(), grid_hashes: %{})
      |> reader_view()
      |> refresh()

    {:noreply,
     if(save?, do: push_event(socket, "save-sessions-view", %{view: view}), else: socket)}
  end

  defp change_view(socket, _, _), do: {:noreply, socket}

  defp reader_view(socket) do
    {next, effects} =
      GridReader.step(
        socket.assigns.grid_reader,
        {:view,
         %{shown: socket.assigns.sessions_view == :grid, visible: socket.assigns.page_visible}},
        %{}
      )

    socket |> assign(:grid_reader, next) |> reader_effects(effects)
  end

  defp reader_effects(socket, effects) do
    Enum.reduce(effects, socket, fn
      {:cancel, :capture}, acc ->
        cancel_async(acc, :grid_capture)

      {:timer, :check}, acc ->
        schedule_check(acc)

      {:retry, :visible}, acc ->
        assign(
          acc,
          :grid_read_at,
          Map.drop(acc.assigns.grid_read_at, MapSet.to_list(acc.assigns.visible_ids))
        )
    end)
  end

  defp cancel_check(socket) do
    if socket.assigns.check_timer, do: Process.cancel_timer(socket.assigns.check_timer)
    assign(socket, check_timer: nil, check_token: nil)
  end

  defp schedule_check(socket) do
    socket = cancel_check(socket)
    token = make_ref()
    timer = Process.send_after(self(), {:check_connection, token}, 3_000)
    assign(socket, check_timer: timer, check_token: token)
  end

  defp read_grid(socket) do
    clock =
      Application.get_env(:foreman, :grid_clock, fn -> System.monotonic_time(:millisecond) end)

    now = clock.()

    rows =
      GridReader.due(
        Map.values(socket.assigns.grid_rows),
        socket.assigns.visible_ids,
        socket.assigns.grid_read_at,
        now
      )

    {state, effects} =
      GridReader.step(socket.assigns.grid_reader, {:tick, %{due: rows != []}}, %{})

    socket = assign(socket, :grid_reader, state)

    if effects == [capture: :visible] do
      targets = Enum.map(rows, &Map.put(PaneCapture.target(&1), :id, &1.id))
      read_at = Enum.reduce(rows, socket.assigns.grid_read_at, &Map.put(&2, &1.id, now))

      socket
      |> assign(:grid_read_at, read_at)
      |> start_async(:grid_capture, fn -> {rows, PaneCapture.read_batch(targets)} end)
    else
      reader_effects(socket, effects)
    end
  end

  def handle_async(:grid_capture, result, socket) do
    if socket.assigns.grid_reader != :capturing do
      {:noreply, socket}
    else
      {rows, results} =
        case result do
          {:ok, batch} -> batch
          {:exit, _} -> {[], %{failed: {:error, :tmux_unavailable}}}
        end

      rows =
        Enum.filter(rows, fn row ->
          current = socket.assigns.grid_rows[row.id]

          current && is_nil(current.ended_at) &&
            PaneCapture.target(current) == PaneCapture.target(row) &&
            MapSet.member?(socket.assigns.visible_ids, row.id)
        end)

      socket =
        Enum.reduce(rows, socket, fn row, acc ->
          case results[row.id] do
            {:ok, text} ->
              excerpt = GridOutput.excerpt(text, row.harness)
              hash = PaneCapture.hash(excerpt)

              if acc.assigns.grid_hashes[row.id] == hash do
                acc
              else
                {:safe, html} = ForemanWeb.AnsiHtml.to_html(excerpt)

                acc
                |> assign(:grid_hashes, Map.put(acc.assigns.grid_hashes, row.id, hash))
                |> push_event("grid_output", %{
                  id: row.id,
                  html: IO.iodata_to_binary(html),
                  empty: ForemanWeb.AnsiHtml.blank?(excerpt)
                })
              end

            _ ->
              acc
          end
        end)

      ok? = Enum.all?(results, fn {_, result} -> match?({:ok, _}, result) end)

      {reader, effects} =
        GridReader.step(socket.assigns.grid_reader, if(ok?, do: :captured, else: :failed), %{})

      {connection, []} =
        Foreman.SessionsConnection.step(
          socket.assigns.connection,
          if(ok?, do: :read_ok, else: :read_failed),
          %{}
        )

      changed? = connection != socket.assigns.connection

      socket =
        assign(socket,
          grid_reader: reader,
          connection: connection,
          updated_at: if(ok?, do: DateTime.utc_now(), else: socket.assigns.updated_at)
        )

      socket = reader_effects(socket, effects)
      {:noreply, if(changed?, do: refresh(socket), else: socket)}
    end
  end

  @note_rows %{
    "sent" => {"Sent", "bg-success"},
    "waiting" => {"Waiting to send (working)", "bg-info"},
    "expired" => {"Not sent: still busy after 10 min", "bg-warning"},
    "ended" => {"Not sent: ended", "bg-foreground-softer"},
    "not_entered" =>
      {"Not sent: its prompt had other text. The note is in its prompt box without Enter.",
       "bg-warning"},
    "failed_while_typing" =>
      {"The note may not have been sent. The board stopped while typing it.", "bg-warning"},
    "cancelled" => {"Not sent: cancelled", "bg-foreground-softer"}
  }

  defp note_row(state), do: Map.fetch!(@note_rows, state)

  defp refresh_note_results(%{assigns: %{note_results: nil}} = socket), do: socket

  defp refresh_note_results(%{assigns: %{note_results: results}} = socket),
    do:
      assign(
        socket,
        :note_results,
        Foreman.CoordinatorNote.results(Enum.map(results.targets, & &1.note_id))
      )

  @max_note_ids 500

  defp note_results(ids) when is_binary(ids) do
    ids =
      ids
      |> String.split(",", trim: true)
      |> Enum.take(@max_note_ids)
      |> Enum.flat_map(fn id ->
        case Integer.parse(id) do
          {id, ""} -> [id]
          _ -> []
        end
      end)

    case ids != [] && Foreman.CoordinatorNote.results(ids) do
      %{targets: [_ | _]} = results -> results
      _ -> nil
    end
  end

  defp note_results(_), do: nil

  defp tmux_opts, do: Application.get_env(:foreman, :session_tree_tmux, [])

  defp snooze_session(id, until, now) do
    Foreman.Snoozes.put("session", id, until, now: now)
  rescue
    e ->
      if Repo.unavailable?(e), do: {:error, :database}, else: reraise(e, __STACKTRACE__)
  end

  defp note_form(text \\ "") do
    {%{text: text}, %{text: :string}} |> Ecto.Changeset.change() |> to_form(as: :note)
  end

  defp toggle(socket, field) do
    {next, []} = Foreman.Initiatives.Disclosure.step(socket.assigns[field], :toggle, %{})
    assign(socket, field, next)
  end

  defp check_connection(socket) do
    rows = Repo.all(from s in AgentSession, where: is_nil(s.ended_at))

    sockets =
      rows
      |> Enum.map(fn row ->
        if row.tmux_server == "board",
          do: Application.get_env(:foreman, :planning_tmux_socket, "foreman"),
          else: Application.get_env(:foreman, :external_tmux_socket, "default")
      end)
      |> Enum.uniq()

    ok? =
      Enum.all?(sockets, fn server ->
        match?({:ok, _}, Foreman.SessionTargets.list(Keyword.put(tmux_opts(), :socket, server)))
      end)

    {next, []} =
      Foreman.SessionsConnection.step(
        socket.assigns.connection,
        if(ok?, do: :read_ok, else: :read_failed),
        %{}
      )

    socket
    |> assign(
      connection: next,
      updated_at: if(ok?, do: DateTime.utc_now(), else: socket.assigns.updated_at)
    )
    |> refresh()
  end

  @doc "The sessions the tree draws, in its order, as `{id, done?}`: the `n` key's Done order."
  def page_order do
    tree = SessionTree.build(entries(false), visible_card_ids: visible_card_ids())
    for item <- tree.rows, not item.group, do: {item.id, item.view.label == "Done"}
  end

  defp entries(unreadable?, untils \\ Foreman.Snoozes.session_untils()) do
    Repo.all(AgentSession)
    |> Enum.map(fn row ->
      %{
        row: row,
        facts:
          Map.put(
            AgentSessions.label_facts(row, session_untils: untils),
            :pane_unreadable,
            unreadable?
          ),
        cards: AgentSessions.open_cards(row.id)
      }
    end)
  end

  defp visible_card_ids, do: MapSet.new(Foreman.Requests.pending_visible(), & &1.id)

  defp refresh(socket) do
    socket = refresh_note_results(socket)
    pinned = AgentSessions.pinned()
    untils = Foreman.Snoozes.session_untils()
    entries = entries(socket.assigns.connection == :tmux_error, untils)

    tree =
      SessionTree.build(entries,
        show_ended: socket.assigns.ended == :expanded,
        visible_card_ids: visible_card_ids()
      )

    waiting_builds = MapSet.new(tree.waiting, & &1.id)
    previous = socket.assigns.waiting_builds || waiting_builds
    newly_waiting = MapSet.difference(waiting_builds, previous)

    socket =
      tree.rows
      |> Enum.reject(& &1.group)
      |> Enum.filter(&(&1.row.kind == "build" and MapSet.member?(newly_waiting, &1.id)))
      |> Enum.flat_map(& &1.ancestors)
      |> Enum.uniq()
      |> Enum.reduce(socket, fn id, acc ->
        {next, []} =
          Foreman.SessionDisclosure.step(
            Map.get(acc.assigns.disclosures, id, :expanded),
            :waiting,
            %{}
          )

        acc
        |> assign(:disclosures, Map.put(acc.assigns.disclosures, id, next))
        |> push_event("save-collapse", %{id: id, collapsed: false})
      end)
      |> assign(:waiting_builds, waiting_builds)

    rows =
      Enum.map(tree.rows, fn item ->
        if item.group,
          do: item,
          else:
            Map.merge(item, %{
              hidden:
                Enum.any?(
                  item.ancestors,
                  &(Map.get(socket.assigns.disclosures, &1) == :collapsed)
                ),
              collapsed: Map.get(socket.assigns.disclosures, item.id) == :collapsed,
              build_counts: build_counts(tree.rows, item.id),
              children_live:
                Enum.any?(entries, &(&1.row.parent_id == item.id and is_nil(&1.row.ended_at)))
            })
      end)

    grid =
      if socket.assigns.sessions_view == :grid do
        rows
        |> SessionGrid.build()
        |> Enum.map(fn item ->
          if item.group,
            do: item,
            else: Map.put(item, :title, Foreman.SessionHistory.title(item.row))
        end)
      else
        []
      end

    grid_rows = rows |> Enum.reject(& &1.group) |> Map.new(&{&1.id, &1.row})
    snoozed_ids = MapSet.new(tree.snoozed, & &1.id)
    shown_pins = Enum.reject(pinned, &MapSet.member?(snoozed_ids, &1.id))

    socket
    |> assign(
      restart_batch: Foreman.RestartBatches.current(),
      grid_rows: grid_rows,
      grid_read_at: Map.take(socket.assigns.grid_read_at, Map.keys(grid_rows)),
      grid_hashes: Map.take(socket.assigns.grid_hashes, Map.keys(grid_rows)),
      total: Enum.count(rows, &(not &1.group)),
      working: Enum.count(rows, &(not &1.group and &1.view.label == "Working")),
      review: Enum.count(rows, &(not &1.group and &1.view.label == "In review")),
      ended_form:
        {%{ended: socket.assigns.ended == :expanded}, %{ended: :boolean}}
        |> Ecto.Changeset.change()
        |> to_form(as: :filter),
      pinned_count: length(pinned),
      pinned_shown: length(shown_pins),
      snoozed_count: length(tree.snoozed),
      ended_count: tree.ended_count,
      waiting_count: length(tree.waiting),
      done_count: Enum.count(rows, &(not &1.group and &1.view.label == "Done")),
      coordinator_ids: entries |> Enum.reject(&(&1.row.kind == "build")) |> Enum.map(& &1.row.id)
    )
    |> stream(
      :pinned_rows,
      Enum.map(shown_pins, fn row ->
        %{
          id: row.id,
          row: row,
          view:
            row
            |> AgentSessions.label_facts(session_untils: untils)
            |> Map.put(:pane_unreadable, socket.assigns.connection == :tmux_error)
            |> SessionState.view(),
          children_live: false,
          coordinator: if(row.kind == "build", do: AgentSessions.coordinator(row)),
          title: Foreman.SessionHistory.title(row)
        }
      end),
      reset: true
    )
    |> stream(:grid_items, grid, reset: true)
    |> stream(:rows, rows, reset: true)
    |> stream(:waiting_rows, tree.waiting, reset: true)
    |> stream(:snoozed_rows, tree.snoozed, reset: true)
    |> stream(:done_rows, Enum.filter(rows, &(not &1.group and &1.view.label == "Done")),
      reset: true
    )
  end

  defp build_counts(rows, parent) do
    builds =
      Enum.filter(rows, &(not &1.group and &1.row.kind == "build" and &1.row.parent_id == parent))

    waiting = Enum.count(builds, &(&1.view.label == "Waiting on you"))
    done = Enum.count(builds, &(&1.view.label == "Done"))
    if waiting + done > 0, do: "#{waiting} waiting · #{done} done"
  end

  def render(assigns) do
    ~H"""
    <Layouts.app
      socket={@socket}
      panels={@panels}
      flash={@flash}
      active={:sessions}
      repos={@repos}
      pending_count={@pending_count}
      drawer_state={@drawer_state}
      streams={@streams}
    >
      <div id="sessions-page" class="bb-sessions">
        <header class="flex flex-wrap items-center justify-between gap-3 mb-4">
          <h1 class="text-xl font-semibold">Sessions</h1>
          <div class="flex flex-wrap items-center gap-3">
            <button
              id="note-coordinators"
              class="bb-tbtn"
              phx-click="toggle-note"
              aria-expanded={to_string(@note == :expanded)}
            >
              Note to all coordinators
            </button>
            <span id="sessions-live-line" class="bb-sessions-online text-xs text-foreground-softer">
              <span class={[
                "bb-session-dot",
                @connection == :live && "bg-success",
                @connection == :tmux_error && "bg-warning",
                @connection == :connecting && "bg-sunken"
              ]}>
              </span>
              <%= case @connection do %>
                <% :connecting -> %>
                  Connecting…
                <% :live -> %>
                  Live · updated <ForemanWeb.TicketDetail.timestamp at={@updated_at} />
                <% :tmux_error -> %>
                  tmux does not answer · last read
                  <ForemanWeb.TicketDetail.timestamp at={@updated_at} />
              <% end %>
            </span>
            <span class="bb-sessions-offline text-xs text-foreground-softer">
              Not connected · updated <ForemanWeb.TicketDetail.timestamp at={@updated_at} />
            </span>
          </div>
        </header>
        <ForemanWeb.StatusLine.status_line
          id="sessions-disconnected"
          kind={:error}
          class="bb-sessions-offline mb-3"
        >
          Not connected to the board. Trying again…
          <a href="/sessions" class="bb-tbtn">Reload page</a>
        </ForemanWeb.StatusLine.status_line>
        <ForemanWeb.StatusLine.status_line
          :if={@connection == :tmux_error}
          id="sessions-tmux-error"
          kind={:error}
          class="mb-3"
        >
          Cannot read tmux. States can be out of date.
          <button id="sessions-retry" class="bb-tbtn" phx-click="retry" phx-disable-with="Trying…">
            Try again now
          </button>
        </ForemanWeb.StatusLine.status_line>
        <div
          id="sessions-content"
          class="bb-sessions-content"
          phx-disconnected={JS.set_attribute({"inert", ""})}
          phx-connected={JS.remove_attribute("inert")}
        >
          <ForemanWeb.RestartBanner.banner :if={@restart_batch} batch={@restart_batch} />
          <.form
            :if={@note == :expanded}
            for={@note_form}
            id="coordinator-note-form"
            phx-change="edit-note"
            phx-submit="send-note"
            class="bb-panel mb-3 flex items-end gap-3"
          >
            <div class="flex-1">
              <.input
                field={@note_form[:text]}
                label="Note to all coordinators"
                class="w-full rounded-md border border-base bg-base px-3 py-2 text-sm focus:outline-primary"
                required
              />
            </div>
            <button
              id="send-coordinator-note"
              class="inline-flex shrink-0 whitespace-nowrap rounded-md bg-primary px-3 py-2 text-sm font-medium text-foreground-primary hover:opacity-90 transition-opacity"
              phx-disable-with="Sending…"
            >
              Send note
            </button>
          </.form>
          <section
            :if={@note_results}
            id="note-results"
            class="bb-panel mb-3"
            aria-labelledby="note-results-title"
          >
            <div class="flex items-center justify-between gap-3">
              <h2 id="note-results-title" class="text-sm font-semibold">
                Note to all coordinators
              </h2>
              <.link
                id="note-results-close"
                patch={~p"/sessions"}
                class="bb-iconbtn"
                title="Close note results"
                aria-label="Close note results"
              >
                <.icon name="hero-x-mark" class="size-4" />
              </.link>
            </div>
            <p
              id="note-results-text"
              class="mt-0.5 truncate text-xs text-foreground-softer"
              title={@note_results.text}
            >
              {@note_results.text}
            </p>
            <ul class="mt-2 flex flex-col gap-1.5">
              <li
                :for={target <- @note_results.targets}
                id={"note-target-#{target.session_id}"}
                data-state={target.state}
                class="grid grid-cols-[minmax(0,40%)_minmax(0,1fr)] items-baseline gap-x-3 text-sm sm:grid-cols-[14rem_minmax(0,1fr)]"
              >
                <span class="flex min-w-0 items-center">
                  <span
                    class={["bb-session-dot shrink-0", elem(note_row(target.state), 1)]}
                    aria-hidden="true"
                  >
                  </span>
                  <span class="truncate font-mono text-xs" title={target.name}>{target.name}</span>
                </span>
                <span class="min-w-0">
                  {elem(note_row(target.state), 0)}
                  <span
                    :if={target.at && target.state in ["sent", "expired"]}
                    class="ml-1 text-xs text-foreground-softer"
                  >
                    <ForemanWeb.TicketDetail.timestamp at={target.at} />
                  </span>
                </span>
              </li>
            </ul>
          </section>
          <%= case @result do %>
            <% {kind, text} -> %>
              <ForemanWeb.StatusLine.status_line id="sessions-result" kind={kind} class="mb-3">
                {text}
              </ForemanWeb.StatusLine.status_line>
            <% _ -> %>
          <% end %>
          <div
            id="sessions-view-switch"
            class="bb-view-switch mb-3"
            role="group"
            aria-label="Sessions view"
          >
            <button
              :for={view <- [:tree, :grid]}
              id={"sessions-view-#{view}"}
              phx-click="sessions-view"
              phx-value-view={view}
              aria-pressed={to_string(@sessions_view == view)}
              class="bb-tbtn"
            >
              {if view == :tree, do: "Tree", else: "Grid"}
            </button>
          </div>
          <section :if={@pinned_shown > 0} id="pinned-group" class="bb-pinned-group mb-4">
            <h2 class="font-semibold mb-2">
              Pinned <span class="text-foreground-softer">{@pinned_shown}</span>
            </h2>
            <div
              id="pinned-sessions"
              phx-update="stream"
              class={
                if @sessions_view == :grid, do: "bb-pinned-grid", else: "bb-panel bb-session-panel"
              }
            >
              <div
                :for={{id, item} <- @streams.pinned_rows}
                id={id}
                data-key-row={if @sessions_view == :tree, do: "/sessions/#{item.id}"}
                data-key-peek={if @sessions_view == :tree, do: item.id}
              >
                <%= if @sessions_view == :grid do %>
                  <SessionGrid.card
                    item={item}
                    connection={@connection}
                    prefix="pinned-"
                    preview={false}
                  />
                <% else %>
                  <div class={[
                    "bb-session-row bb-pinned-row",
                    item.row.ended_at && "bb-session-ended"
                  ]}>
                    <.link
                      id={"pinned-link-#{item.id}"}
                      navigate={~p"/sessions/#{item.id}"}
                      class="bb-session-row-link"
                      aria-label={"Open #{item.row.name}"}
                    >
                      <span class="sr-only">Open {item.row.name}</span>
                    </.link>
                    <div class="bb-session-name">
                      <span class="truncate font-mono text-xs" title={item.row.name}>
                        {item.row.name}
                      </span>
                      <span :if={item.row.kind != "build"} class="bb-session-kind">
                        {if item.row.kind == "main_coordinator", do: "main", else: "epic"}
                      </span>
                      <span
                        :if={item.coordinator}
                        id={"pinned-from-#{item.id}"}
                        class="bb-session-from truncate text-xs text-foreground-softer"
                        title={"from #{item.coordinator.name}"}
                      >
                        from {item.coordinator.name}
                      </span>
                    </div>
                    <div
                      class="bb-session-ticket truncate font-mono text-xs text-foreground-softer"
                      title={
                        Enum.join(Enum.reject([item.row.ticket, item.row.branch], &is_nil/1), " · ")
                      }
                    >
                      {item.row.ticket} <span :if={item.row.branch}>· {item.row.branch}</span>
                    </div>
                    <div
                      class="bb-session-harness truncate text-xs text-foreground-softer"
                      title={"#{item.row.harness} · #{item.row.model}"}
                    >
                      {item.row.harness} · {item.row.model}
                    </div>
                    <div class="bb-session-state">
                      <SessionState.badge id={"pinned-state-#{item.id}"} view={item.view} />
                    </div>
                    <div class="bb-session-actions">
                      <ForemanWeb.SessionActions.seen
                        row={item.row}
                        view={item.view}
                        prefix="pinned-"
                      />
                      <ForemanWeb.SessionActions.pin row={item.row} prefix="pinned-" />
                      <ForemanWeb.SessionActions.snooze
                        row={item.row}
                        view={item.view}
                        prefix="pinned-"
                      />
                      <ForemanWeb.Panels.button
                        id={"pinned-peek-#{item.id}"}
                        session_id={item.id}
                        name={item.row.name}
                      />
                      <button
                        id={"pinned-focus-#{item.id}"}
                        class="bb-iconbtn bb-session-focus"
                        phx-click="focus"
                        phx-value-id={item.id}
                        disabled={item.row.ended_at != nil or @connection == :tmux_error}
                        title="Focus terminal"
                        aria-label={"Focus #{item.row.name}"}
                      >
                        <.icon name="hero-command-line" class="size-4" />
                      </button>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </section>
          <section :if={@waiting_count > 0} id="waiting-strip" class="mb-4">
            <h2 class="font-semibold mb-2">
              Waiting on you <span class="text-foreground-softer">{@waiting_count}</span>
            </h2>
            <div
              id="waiting-sessions"
              phx-update="stream"
              class={["bb-session-waiting", @waiting == :collapsed && "bb-session-waiting-capped"]}
            >
              <div
                :for={{id, item} <- @streams.waiting_rows}
                id={id}
                class="bb-session-wait relative"
                data-key-row={item.href}
                data-key-peek={item.row.id}
              >
                <.link navigate={item.href} class="bb-session-row-link" aria-label={item.action}>
                  <span class="sr-only">{item.action}</span>
                </.link>
                <ForemanWeb.Panels.button
                  id={"waiting-peek-#{item.id}"}
                  session_id={item.row.id}
                  name={item.row.name}
                />
                <span class="font-medium text-xs" title={item.action}>{item.action}</span>
                <span
                  id={"waiting-name-#{item.id}"}
                  class="text-xs text-foreground-softer truncate"
                  title={item.row.name}
                >
                  {item.row.name} ·
                  <ForemanWeb.TicketDetail.timestamp at={
                    item.facts.card_at || item.row.state_at || item.row.started_at
                  } />
                </span>
              </div>
            </div>
            <button
              :if={@waiting_count > 4}
              id="show-all-waiting"
              class={["bb-tbtn mt-2", @waiting_count <= 6 && "bb-session-show-all-narrow"]}
              phx-click="toggle-waiting"
            >
              {if @waiting == :collapsed, do: "Show all #{@waiting_count}", else: "Show fewer"}
            </button>
          </section>
          <section :if={@done_count > 0} id="done-strip" class="mb-4">
            <h2 class="font-semibold mb-2">
              Done <span id="done-count" class="text-foreground-softer">{@done_count}</span>
            </h2>
            <div
              id="done-sessions"
              phx-update="stream"
              class="bb-session-waiting"
            >
              <div
                :for={{id, item} <- @streams.done_rows}
                id={id}
                class="bb-session-wait bb-session-done relative"
                data-key-row={~p"/sessions/#{item.id}"}
                data-key-peek={item.id}
              >
                <.link
                  navigate={~p"/sessions/#{item.id}"}
                  class="bb-session-row-link"
                  aria-label={"Open #{item.row.name}"}
                >
                  <span class="sr-only">Open {item.row.name}</span>
                </.link>
                <ForemanWeb.Panels.button
                  id={"done-peek-#{item.id}"}
                  session_id={item.id}
                  name={item.row.name}
                />
                <span
                  id={"done-name-#{item.id}"}
                  class="font-medium text-xs truncate"
                  title={item.row.name}
                >
                  {item.row.name}
                </span>
                <span
                  id={"done-time-#{item.id}"}
                  class="text-xs text-foreground-softer truncate"
                  title={ForemanWeb.SnoozeUI.full_time(item.row.finished_at)}
                >
                  {item.view.second}
                </span>
              </div>
            </div>
          </section>
          <section id="all-sessions" class="bb-panel bb-session-panel">
            <div class="flex flex-wrap justify-between items-center gap-2 p-4 border-b border-base">
              <h2 class="font-semibold">
                All sessions {@total}
                <span class="font-normal text-xs text-foreground-softer">
                  · {@working} working · {@review} in review
                </span>
              </h2>
              <.form
                for={@ended_form}
                id="show-ended-form"
                phx-change="toggle-ended"
                class="bb-session-filter"
              >
                <.input
                  type="checkbox"
                  class="size-4 cursor-pointer rounded border border-base accent-primary"
                  id="show-ended"
                  field={@ended_form[:ended]}
                  label={"Show ended (last 7 days) · #{@ended_count}"}
                />
              </.form>
            </div>
            <div :if={@connection == :connecting} id="sessions-loading" class="p-4">
              <p>Loading sessions…</p>
              <div id="sessions-grid-loading" hidden={@sessions_view != :grid}>
                <div :for={n <- 1..3} id={"grid-skeleton-#{n}"} class="bb-grid-skeleton">
                  <div :for={_ <- 1..4} class="h-32 bg-sunken rounded"></div>
                </div>
              </div>
              <div hidden={@sessions_view != :tree}>
                <div
                  :for={n <- 1..5}
                  class="h-8 my-2 bg-sunken rounded"
                  style={"margin-left: #{rem(n, 3) * 28}px"}
                >
                </div>
              </div>
            </div>
            <div
              :if={@total == 0 and @connection != :connecting}
              id="sessions-empty"
              class="m-4 p-8 border border-dashed border-base rounded-lg"
            >
              <h2 class="font-semibold">No sessions are running</h2>
              <p class="text-foreground-softer my-2">
                {if @ended == :expanded,
                  do: "No sessions ended in the last 7 days.",
                  else: "Coordinators and their builds show here while they run."}
              </p>
              <button
                id="start-main-coordinator"
                class="inline-flex whitespace-nowrap rounded-md bg-primary px-3 py-2 text-sm font-medium text-foreground-primary hover:opacity-90 transition-opacity"
                phx-click="start-main"
                phx-disable-with="Starting…"
              >
                Start main coordinator
              </button>
            </div>
            <div
              id="session-grid"
              phx-update="stream"
              hidden={@sessions_view != :grid or @connection == :connecting}
              class={["bb-session-grid", @connection == :tmux_error && "bb-grid-stale"]}
            >
              <div
                :for={{id, item} <- @streams.grid_items}
                id={id}
                class={if item.group, do: "bb-grid-heading", else: "bb-grid-cell"}
                hidden={Map.get(item, :hidden, false)}
              >
                <%= if item.group do %>
                  <h3 class="text-sm font-semibold flex flex-wrap items-center gap-2">
                    <button
                      :if={item.coordinator_id}
                      id={"grid-collapse-#{item.coordinator_id}"}
                      phx-click="collapse"
                      phx-value-id={item.coordinator_id}
                      aria-expanded={to_string(!item.collapsed)}
                      aria-label={"Toggle #{item.name}"}
                      class="bb-iconbtn"
                    >
                      <.icon
                        name={if item.collapsed, do: "hero-chevron-right", else: "hero-chevron-down"}
                        class="size-3.5"
                      />
                    </button>
                    {item.name}
                    <span
                      :if={item.collapsed && item.build_counts}
                      id={"grid-build-counts-#{item.coordinator_id}"}
                      class="text-xs font-normal text-foreground-softer"
                    >
                      {item.build_counts}
                    </span>
                  </h3>
                <% else %>
                  <SessionGrid.card item={item} connection={@connection} />
                <% end %>
              </div>
            </div>
            <div
              id="session-tree"
              phx-update="stream"
              hidden={@connection == :connecting or @sessions_view != :tree}
            >
              <div
                :for={{id, item} <- @streams.rows}
                id={id}
                hidden={!item.group && item.hidden}
                data-key-row={if !item.group, do: "/sessions/#{item.id}"}
                data-key-peek={if !item.group, do: item.id}
              >
                <%= if item.group do %>
                  <div id="sessions-unassigned" class="bb-session-unassigned">
                    <strong>Unassigned</strong><span>The board knows these sessions but not the coordinator that started them.</span>
                  </div>
                <% else %>
                  <div
                    class={["bb-session-row", item.row.ended_at && "bb-session-ended"]}
                    style={"--session-depth: #{item.depth}"}
                  >
                    <.link
                      id={"session-link-#{item.id}"}
                      navigate={~p"/sessions/#{item.id}"}
                      class="bb-session-row-link"
                      aria-label={"Open #{item.row.name}"}
                    >
                      <span class="sr-only">Open {item.row.name}</span>
                    </.link>
                    <div class="bb-session-name">
                      <button
                        :if={item.row.kind != "build"}
                        id={"collapse-#{item.id}"}
                        class="bb-session-collapse"
                        phx-click="collapse"
                        phx-value-id={item.id}
                        aria-label={"Toggle #{item.row.name}"}
                        aria-expanded={to_string(!item.collapsed)}
                      >
                        <.icon
                          name={
                            if(item.collapsed, do: "hero-chevron-right", else: "hero-chevron-down")
                          }
                          class="size-3.5"
                        />
                      </button>
                      <span class="truncate font-mono text-xs" title={item.row.name}>
                        {item.row.name}
                      </span>
                      <span :if={item.row.kind != "build"} class="bb-session-kind">
                        {if item.row.kind == "main_coordinator", do: "main", else: "epic"}
                      </span>
                      <span
                        :if={item.collapsed && item.build_counts}
                        id={"build-counts-#{item.id}"}
                        class="bb-session-build-counts text-xs text-foreground-softer whitespace-nowrap"
                      >
                        {item.build_counts}
                      </span>
                    </div>
                    <div
                      class="bb-session-ticket truncate font-mono text-xs text-foreground-softer"
                      title={
                        Enum.join(Enum.reject([item.row.ticket, item.row.branch], &is_nil/1), " · ")
                      }
                    >
                      {item.row.ticket} <span :if={item.row.branch}>· {item.row.branch}</span>
                    </div>
                    <div
                      class="bb-session-harness truncate text-xs text-foreground-softer"
                      title={"#{item.row.harness} · #{item.row.model}"}
                    >
                      {item.row.harness} · {item.row.model}
                    </div>
                    <div class="bb-session-state">
                      <SessionState.badge id={"tree-state-#{item.id}"} view={item.view} />
                      <span
                        :if={item.row.ended_at && item.children_live}
                        class="text-xs text-foreground-softer"
                      >
                        Its builds still run
                      </span>
                      <.icon
                        :if={item.facts.parent_ended_at}
                        name="hero-exclamation-triangle"
                        class="size-3.5 text-warning"
                      />
                    </div>
                    <div class="bb-session-actions">
                      <ForemanWeb.SessionActions.seen row={item.row} view={item.view} />
                      <ForemanWeb.SessionActions.pin row={item.row} />
                      <ForemanWeb.SessionActions.snooze row={item.row} view={item.view} />
                      <ForemanWeb.Panels.button
                        id={"peek-#{item.id}"}
                        session_id={item.id}
                        name={item.row.name}
                      />
                      <button
                        id={"focus-#{item.id}"}
                        class="bb-iconbtn bb-session-focus"
                        phx-click="focus"
                        phx-value-id={item.id}
                        disabled={item.row.ended_at != nil or @connection == :tmux_error}
                        title={
                          cond do
                            @connection == :tmux_error -> "tmux does not answer"
                            item.row.ended_at -> "The pane is closed"
                            true -> "Focus terminal"
                          end
                        }
                        aria-label={"Focus #{item.row.name}"}
                      >
                        <.icon name="hero-command-line" class="size-4" />
                      </button>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </section>
          <details
            :if={@snoozed_count > 0}
            id="snoozed-sessions"
            class="mt-4 rounded-xl border border-base"
            phx-mounted={JS.ignore_attributes("open")}
          >
            <summary class="cursor-pointer px-4 py-3 text-sm font-medium text-foreground-softer">
              Snoozed <span id="snoozed-count">{@snoozed_count}</span>
            </summary>
            <div
              id="snoozed-session-rows"
              phx-update="stream"
              class="divide-y divide-base border-t border-base"
            >
              <div
                :for={{id, item} <- @streams.snoozed_rows}
                id={id}
                class="relative flex flex-wrap items-center gap-3 px-4 py-2 text-sm"
                data-key-row={~p"/sessions/#{item.id}"}
                data-key-peek={item.id}
              >
                <.link
                  navigate={~p"/sessions/#{item.id}"}
                  class="min-w-0 flex-1 truncate font-mono text-xs hover:underline"
                  title={item.row.name}
                >
                  {item.row.name}
                </.link>
                <span id={"snoozed-until-#{item.id}"} class="text-xs text-foreground-softer">
                  until <ForemanWeb.SnoozeUI.time at={item.until} />
                </span>
                <button
                  id={"wake-session-#{item.id}"}
                  type="button"
                  class="bb-tbtn"
                  phx-click="wake-session"
                  phx-value-id={item.id}
                  aria-label={"Wake #{item.row.name}"}
                >
                  Wake
                </button>
              </div>
            </div>
          </details>
        </div>
        <SessionGrid.observer />
        <div
          id="session-collapse-storage"
          phx-hook=".SessionCollapse"
          phx-update="ignore"
          data-ids={Jason.encode!(@coordinator_ids)}
        >
        </div>
        <script :type={Phoenix.LiveView.ColocatedHook} name=".SessionCollapse">
          export default {
            mounted() {
              try {
                const ids = JSON.parse(this.el.dataset.ids).filter(id => localStorage.getItem(`foreman:session-collapsed:${id}`) === "true")
                this.pushEvent("restore-collapse", {ids})
              } catch (_) {}
              this.handleEvent("save-collapse", ({id, collapsed}) => {
                try { localStorage.setItem(`foreman:session-collapsed:${id}`, String(collapsed)) } catch (_) {}
              })
            }
          }
        </script>
      </div>
    </Layouts.app>
    """
  end
end
