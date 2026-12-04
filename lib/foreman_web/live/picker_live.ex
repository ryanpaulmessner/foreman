defmodule ForemanWeb.PickerLive do
  @moduledoc """
  The go-to picker (spec decision 3): one process per open picker, mounted by
  `ForemanWeb.Panels`. It reads the list when it opens and again on each board event, and
  asks the page's panel controller to go to a row or to peek at a session.
  """
  use ForemanWeb, :live_view
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, Picker, Repo}
  alias ForemanWeb.SessionState
  alias Fluxon.Components.Button

  @reconcile_ms 3_000
  @pages [
    {"needs-you", "Needs you", "/needs-you", "hero-inbox"},
    {"sessions", "Sessions", "/sessions", "hero-rectangle-stack"},
    {"answers", "Answers", "/answers", "hero-chat-bubble-left-right"},
    {"initiatives", "Initiatives", "/", "hero-bars-3-bottom-left"},
    {"week", "This week", "/week", "hero-calendar-days"},
    {"pull-requests", "Pull requests", "/pull-requests", "hero-code-bracket"},
    {"previews", "Previews", "/previews", "hero-eye"},
    {"settings", "Settings", "/settings", "hero-cog-6-tooth"}
  ]
  @groups [
    waiting: "Waiting on you",
    done: "Done",
    working: "Working",
    idle: "Idle",
    cards: "Cards",
    pages: "Pages"
  ]
  @empty_status %{waiting: "waiting on you", done: "done", working: "working", idle: "idle"}

  def mount(_, session, socket) do
    if connected?(socket) do
      Foreman.Events.subscribe()
      Process.send_after(self(), :reconcile, @reconcile_ms)
    end

    {:ok,
     socket
     |> assign(
       path: session["path"],
       query: "",
       chip: nil,
       selected: nil,
       form: to_form(%{"q" => ""}, as: :picker)
     )
     |> load()}
  end

  def handle_info(:reconcile, socket) do
    Process.send_after(self(), :reconcile, @reconcile_ms)
    {:noreply, load(socket)}
  end

  def handle_info({:notification, :foreman_events, _}, socket), do: {:noreply, load(socket)}
  def handle_info(_, socket), do: {:noreply, socket}

  def handle_event("query", %{"picker" => %{"q" => query}}, socket) when is_binary(query),
    do:
      {:noreply,
       socket
       |> assign(query: query, selected: nil, form: to_form(%{"q" => query}, as: :picker))
       |> refilter()}

  # From the box (a chip key then Space) a chip is set and the letter leaves the box; a
  # click toggles the chip and keeps the text.
  def handle_event("chip", %{"key" => key, "box" => true}, socket) do
    case Picker.status_for_key(key) do
      nil ->
        {:noreply, socket}

      status ->
        {:noreply,
         socket
         |> assign(chip: status, selected: nil, query: "")
         |> assign(form: to_form(%{"q" => ""}, as: :picker))
         |> refilter()}
    end
  end

  def handle_event("chip", %{"key" => key}, socket) do
    status = Picker.status_for_key(key)
    chip = if status == socket.assigns.chip, do: nil, else: status
    {:noreply, socket |> assign(chip: chip, selected: nil) |> refilter()}
  end

  def handle_event("clear-chip", _, socket),
    do: {:noreply, socket |> assign(chip: nil, selected: nil) |> refilter()}

  def handle_event("move", %{"by" => by}, socket) when by in [-1, 1] do
    keys = Enum.map(socket.assigns.rows, & &1.key)

    selected =
      case Enum.find_index(keys, &(&1 == socket.assigns.selected)) do
        nil -> List.first(keys)
        index -> Enum.at(keys, max(0, min(length(keys) - 1, index + by)))
      end

    {:noreply, assign(socket, :selected, selected)}
  end

  def handle_event("open", params, socket) do
    case row(socket, params["key"]) do
      nil -> :ok
      row -> send(socket.parent_pid, {ForemanWeb.Panels, :go, row.href})
    end

    {:noreply, socket}
  end

  def handle_event("peek", params, socket) do
    case row(socket, params["key"]) do
      %{type: :session, id: id} = row when row.peek? ->
        send(socket.parent_pid, {ForemanWeb.Panels, :peek, id})

      _ ->
        :ok
    end

    {:noreply, socket}
  end

  defp row(socket, nil), do: row(socket, socket.assigns.selected)
  defp row(socket, key), do: Enum.find(socket.assigns.rows, &(&1.key == key))

  defp load(socket) do
    own = own_session(socket.assigns.path)
    sessions = Repo.all(from s in AgentSession, where: is_nil(s.ended_at))
    names = parent_names(sessions)

    sessions =
      Enum.map(sessions, fn row ->
        view = SessionState.view(AgentSessions.label_facts(row))
        coordinator = names[row.parent_id]

        %{
          key: "picker-session-#{row.id}",
          type: :session,
          id: row.id,
          status: Picker.status(view.label),
          view: %{view | second: nil},
          kind: String.replace(row.kind, "_", " "),
          href: "/sessions/#{row.id}",
          peek?: row.id != own,
          fields: [
            name: row.name,
            ticket: row.ticket,
            branch: row.branch,
            coordinator: coordinator
          ]
        }
      end)

    cards =
      Foreman.Requests.pending_visible()
      |> ForemanWeb.NeedsYouLive.grouped()
      |> Enum.map(fn %{request: request} ->
        %{
          key: "picker-card-#{request.id}",
          type: :card,
          id: request.id,
          status: nil,
          asker: Foreman.RequestSource.view(request).name,
          href: "/needs-you?card=#{request.id}",
          fields: [question: ForemanWeb.RequestDrawer.question(request)]
        }
      end)

    pages =
      for {slug, name, path, icon} <- @pages do
        %{
          key: "picker-page-#{slug}",
          type: :page,
          status: nil,
          icon: icon,
          href: path,
          fields: [name: name]
        }
      end

    socket |> assign(:items, Picker.arrange(sessions ++ cards ++ pages)) |> refilter()
  end

  defp parent_names(sessions) do
    ids = sessions |> Enum.map(& &1.parent_id) |> Enum.reject(&is_nil/1) |> Enum.uniq()
    Repo.all(from s in AgentSession, where: s.id in ^ids, select: {s.id, s.name}) |> Map.new()
  end

  defp own_session("/sessions/" <> id), do: id
  defp own_session(_), do: nil

  defp refilter(socket) do
    rows = Picker.filter(socket.assigns.items, socket.assigns.query, socket.assigns.chip)
    keys = Enum.map(rows, & &1.key)

    selected =
      if socket.assigns.selected in keys, do: socket.assigns.selected, else: List.first(keys)

    assign(socket, rows: rows, selected: selected)
  end

  defp groups(rows, query) do
    if String.trim(query) == "" do
      rows
      |> Enum.chunk_by(&group/1)
      |> Enum.map(fn [first | _] = rows -> {group(first), rows} end)
    else
      [{nil, rows}]
    end
  end

  defp group(%{type: :session, status: status}), do: status
  defp group(%{type: :card}), do: :cards
  defp group(%{type: :page}), do: :pages

  # The marked letters of one field, or the plain text when the match is elsewhere.
  defp text(row, field) do
    value = row.fields[field] || ""

    case row.match do
      {^field, positions} -> Picker.segments(value, positions)
      _ -> [{value, false}]
    end
  end

  defp matched?(row, field), do: match?({^field, _}, row.match)

  def render(assigns) do
    assigns =
      assign(assigns,
        groups: groups(assigns.rows, assigns.query),
        group_names: @groups,
        statuses: Picker.statuses(),
        chip_label: Picker.status_label(assigns.chip),
        empty_status: @empty_status[assigns.chip]
      )

    ~H"""
    <div id="picker-body" class="bb-picker">
      <%!-- The box's keys; a separate element so its pending events never hold back the box. --%>
      <div
        id="picker-keys"
        phx-hook="PickerBox"
        hidden
        data-chip={@chip}
        data-chips={Enum.map_join(@statuses, & &1.key)}
      >
      </div>
      <h2 id="picker-heading" class="sr-only">Go to</h2>
      <.form
        for={@form}
        id="picker-form"
        class="bb-picker-box"
        phx-change="query"
        phx-submit="open"
      >
        <.icon name="hero-magnifying-glass" class="size-4 shrink-0 text-foreground-softer" />
        <.input
          field={@form[:q]}
          id="picker-input"
          type="text"
          class="bb-picker-input"
          placeholder="Go to a session, a card or a page"
          autocomplete="off"
          spellcheck="false"
          role="combobox"
          aria-label="Go to"
          aria-expanded="true"
          aria-controls="picker-list"
          aria-autocomplete="list"
          aria-activedescendant={@selected}
          data-panel-focus
        />
        <div class="bb-picker-chips" role="group" aria-label="Status filter">
          <button
            :for={chip <- @statuses}
            id={"picker-chip-#{chip.key}"}
            type="button"
            class={["bb-picker-chip", @chip == chip.status && "bb-picker-chip-on"]}
            aria-pressed={to_string(@chip == chip.status)}
            title={"Only #{chip.label} sessions (#{chip.key} then Space)"}
            phx-click={JS.push("chip", value: %{key: chip.key}) |> JS.focus(to: "#picker-input")}
          >
            <.icon :if={@chip == chip.status} name="hero-check" class="size-3.5" />
            {chip.label}
            <kbd :if={@chip != chip.status} aria-hidden="true">{chip.key}</kbd>
          </button>
        </div>
      </.form>
      <div :if={@rows == []} id="picker-empty" class="bb-picker-empty" role="status">
        <p :if={String.trim(@query) != ""}>Nothing matches "{@query}".</p>
        <p :if={String.trim(@query) == ""}>No session is {@empty_status}.</p>
        <Button.button
          :if={@chip}
          id="picker-remove-chip"
          size="sm"
          variant="outline"
          class="mt-3"
          phx-click={JS.push("clear-chip") |> JS.focus(to: "#picker-input")}
        >
          Remove the {@chip_label} filter
        </Button.button>
      </div>
      <div
        :if={@rows != []}
        id="picker-list"
        class="bb-picker-list"
        role="listbox"
        aria-label="Results"
        phx-hook="PickerList"
      >
        <div
          :for={{group, rows} <- @groups}
          id={group && "picker-group-#{group}"}
          role="group"
          aria-labelledby={group && "picker-group-#{group}-name"}
          class="bb-picker-group"
        >
          <p :if={group} id={"picker-group-#{group}-name"} class="bb-label bb-picker-group-name">
            {@group_names[group]}
          </p>
          <div
            :for={row <- rows}
            id={row.key}
            role="option"
            aria-selected={to_string(row.key == @selected)}
            data-picker-row={row.type}
            class="bb-picker-row"
            phx-click="open"
            phx-value-key={row.key}
          >
            <%= case row.type do %>
              <% :session -> %>
                <span class="bb-picker-state">
                  <SessionState.badge id={row.key <> "-state"} view={row.view} />
                </span>
                <span class="bb-picker-main">
                  <span class="bb-picker-name font-mono"><.marked parts={text(row, :name)} /></span>
                  <span class="bb-picker-meta">
                    <span>{row.kind}</span>
                    <span :if={row.fields[:ticket]} class="font-mono">
                      <.marked parts={text(row, :ticket)} />
                    </span>
                    <span :if={matched?(row, :branch)} class="font-mono">
                      <.marked parts={text(row, :branch)} />
                    </span>
                    <span :if={row.fields[:coordinator]}>
                      from <.marked parts={text(row, :coordinator)} />
                    </span>
                  </span>
                </span>
                <button
                  :if={row.peek?}
                  id={"picker-peek-#{row.id}"}
                  type="button"
                  class="bb-iconbtn bb-peek-button"
                  title="Peek"
                  aria-label={"Peek at #{row.fields[:name]}"}
                  phx-click="peek"
                  phx-value-key={row.key}
                >
                  <.icon name="hero-eye" class="size-4" />
                </button>
              <% :card -> %>
                <.icon name="hero-inbox" class="bb-picker-icon size-4" />
                <span class="bb-picker-main">
                  <span class="bb-picker-name"><.marked parts={text(row, :question)} /></span>
                  <span :if={row.asker} class="bb-picker-meta">
                    <span>Card from <span class="font-mono">{row.asker}</span></span>
                  </span>
                  <span :if={!row.asker} class="bb-picker-meta"><span>Card</span></span>
                </span>
              <% :page -> %>
                <.icon name={row.icon} class="bb-picker-icon size-4" />
                <span class="bb-picker-main">
                  <span class="bb-picker-name"><.marked parts={text(row, :name)} /></span>
                </span>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr :parts, :list, required: true

  defp marked(assigns) do
    ~H"""
    <span phx-no-format><%= for {part, mark?} <- @parts do %><mark :if={mark?}>{part}</mark><span :if={!mark?}>{part}</span><% end %></span>
    """
  end
end
