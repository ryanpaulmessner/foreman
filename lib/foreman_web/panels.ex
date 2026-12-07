defmodule ForemanWeb.Panels do
  @moduledoc """
  Shared page hooks. Controls dispatch foreman:panels with event=peek and id. The picker
  (`ForemanWeb.PickerLive`) sends `{ForemanWeb.Panels, :go, href}` or
  `{ForemanWeb.Panels, :peek, id}` to the page it is open on.
  """
  use ForemanWeb, :html
  import Phoenix.LiveView

  def mount(socket) do
    socket
    |> assign(panels: %{state: Foreman.Panels.__fsm__(:initial), id: nil}, panels_uri: nil)
    |> attach_hook(:panels_params, :handle_params, &params/3)
    |> attach_hook(:panels_events, :handle_event, &event/3)
    |> attach_hook(:panels_picker, :handle_info, &info/2)
  end

  defp params(params, uri, socket) do
    path = URI.parse(uri).path

    socket =
      if path in ["/sessions", "/needs-you"], do: select(socket, params["peek"]), else: socket

    {:cont, assign(socket, panels_uri: uri, panels: Map.put(socket.assigns.panels, :path, path))}
  end

  @events Map.new(Foreman.Panels.__fsm__(:events), &{Atom.to_string(&1), &1})
  @peek_states [:peek_open, :keys_over_peek, :picker_over_peek]
  @picker_states [:picker_open, :picker_over_peek]

  defp event("panels", %{"event" => event} = params, socket) when is_map_key(@events, event),
    do: {:halt, apply_event(socket, event, params["id"])}

  defp event("panels", _, socket), do: {:halt, socket}
  defp event(_, _, socket), do: {:cont, socket}

  # Enter on a picker row closes every panel, the peek included, and goes there.
  defp info({__MODULE__, :go, href}, socket),
    do:
      {:halt,
       socket |> transition(:navigate, nil) |> ForemanWeb.Keys.open(href, close_peek: true)}

  defp info({__MODULE__, :peek, id}, socket), do: {:halt, peek(socket, id)}
  defp info(_, socket), do: {:cont, socket}

  @doc "Opens the peek of session `id` over the page, as a Peek control does."
  def peek(socket, id), do: apply_event(socket, "peek", id)

  defp apply_event(socket, event, id) do
    id = if event == "peek" && is_binary(id), do: id
    path = URI.parse(socket.assigns.panels_uri).path
    id = if path == "/sessions/#{id}", do: nil, else: id
    event = if event == "peek" && is_nil(id), do: :close, else: @events[event]
    previous_id = socket.assigns.panels.id
    socket = transition(socket, event, id)
    id = socket.assigns.panels.id

    if path in ["/sessions", "/needs-you"] and id != previous_id do
      uri = URI.parse(socket.assigns.panels_uri)
      query = URI.decode_query(uri.query || "")
      query = if id, do: Map.put(query, "peek", id), else: Map.delete(query, "peek")
      query = URI.encode_query(query)
      push_patch(socket, to: path <> if(query == "", do: "", else: "?" <> query))
    else
      socket
    end
  end

  defp select(%{assigns: %{panels: %{id: id}}} = socket, id), do: socket
  defp select(socket, id), do: transition(socket, if(id, do: :peek, else: :back), id)

  defp transition(socket, event, id) do
    {state, []} = Foreman.Panels.step(socket.assigns.panels.state, event, %{})
    id = if state in @peek_states, do: id || socket.assigns.panels.id
    assign(socket, :panels, %{socket.assigns.panels | state: state, id: id})
  end

  attr :socket, :any, required: true
  attr :panels, :map, required: true

  def panel(assigns) do
    assigns =
      assign(assigns,
        state: assigns.panels.state,
        peek_id: assigns.panels.id,
        path: Map.get(assigns.panels, :path),
        peek?: assigns.panels.state in @peek_states,
        picker?: assigns.panels.state in @picker_states
      )

    ~H"""
    <div
      id="panels-controller"
      phx-hook="Panels"
      data-state={@state}
      data-machine={Jason.encode!(Foreman.Panels.browser_table())}
      data-keys={Jason.encode!(Foreman.Keys.bindings())}
      data-key-machine={Jason.encode!(Foreman.Keys.browser_table())}
    >
      <div
        :if={@peek?}
        id="peek-backdrop"
        class="bb-peek-backdrop"
        phx-click={JS.dispatch("foreman:panels", detail: %{event: "outside"})}
      >
      </div>
      <section
        :if={@peek?}
        id="peek-panel"
        role="dialog"
        inert={@state != :peek_open}
        aria-modal={to_string(@state == :peek_open)}
        aria-labelledby="peek-heading"
        tabindex="-1"
        class="bb-peek-panel"
      >
        {live_render(@socket, ForemanWeb.PeekLive,
          id: "peek-session-#{@peek_id}",
          session: %{"id" => @peek_id}
        )}
      </section>
      <div
        :if={@picker?}
        id="picker-backdrop"
        class="bb-keys-backdrop"
        phx-click={JS.dispatch("foreman:panels", detail: %{event: "outside"})}
      />
      <section
        :if={@picker?}
        id="picker-panel"
        role="dialog"
        aria-modal="true"
        aria-labelledby="picker-heading"
        tabindex="-1"
        class="bb-picker-panel"
      >
        {live_render(@socket, ForemanWeb.PickerLive, id: "picker", session: %{"path" => @path})}
      </section>
      <div
        :if={@state in [:keys_open, :keys_over_peek]}
        id="keys-backdrop"
        class="bb-keys-backdrop"
        phx-click={JS.dispatch("foreman:panels", detail: %{event: "outside"})}
      />
      <section
        :if={@state in [:keys_open, :keys_over_peek]}
        id="keys-panel"
        role="dialog"
        aria-modal="true"
        aria-labelledby="keys-heading"
        tabindex="-1"
        class="bb-keys-panel"
      >
        <header class="flex items-center justify-between gap-4 mb-4">
          <h2 id="keys-heading" class="font-semibold text-lg">Keys</h2>
          <button
            id="keys-close"
            type="button"
            class="bb-iconbtn"
            aria-label="Close Keys"
            phx-click={JS.dispatch("foreman:panels", detail: %{event: "keys"})}
          >
            <.icon name="hero-x-mark" class="size-4" />
          </button>
        </header>
        <table id="keys-table" class="w-full text-sm">
          <tbody>
            <tr
              :for={binding <- Foreman.Keys.bindings()}
              data-key={binding.key}
              data-prefix={binding.prefix || ""}
              data-mod={binding.mod || ""}
            >
              <th scope="row" class="text-left font-mono font-medium py-1.5 pr-6 whitespace-nowrap">
                {binding.label}
              </th>
              <td class="py-1.5 text-foreground-softer">{binding.description}</td>
            </tr>
          </tbody>
          <tbody id="keys-picker-filters">
            <tr>
              <th scope="colgroup" colspan="2" class="text-left font-medium pt-4 pb-1.5">
                In the go-to picker
              </th>
            </tr>
            <tr :for={filter <- Foreman.Keys.picker_filters()} data-picker-filter={filter.key}>
              <th scope="row" class="text-left font-mono font-medium py-1.5 pr-6 whitespace-nowrap">
                {filter.label}
              </th>
              <td class="py-1.5 text-foreground-softer">{filter.description}</td>
            </tr>
          </tbody>
        </table>
        <p class="mt-4 text-xs text-foreground-softer">
          Esc closes this. Keys do nothing while you type in a box.
        </p>
      </section>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :session_id, :string, required: true
  attr :name, :string, required: true
  attr :class, :string, default: ""

  def button(assigns) do
    ~H"""
    <button
      id={@id}
      type="button"
      class={["bb-iconbtn bb-peek-button", @class]}
      title="Peek"
      aria-label={"Peek at #{@name}"}
      phx-click={JS.dispatch("foreman:panels", detail: %{event: "peek", id: @session_id})}
    >
      <.icon name="hero-eye" class="size-4" />
    </button>
    """
  end
end
