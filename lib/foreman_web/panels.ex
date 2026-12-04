defmodule ForemanWeb.Panels do
  @moduledoc "Shared page hooks. Controls dispatch foreman:panels with event=peek and id."
  use ForemanWeb, :html
  import Phoenix.LiveView

  def mount(socket) do
    socket
    |> assign(panels: %{state: Foreman.Panels.__fsm__(:initial), id: nil}, panels_uri: nil)
    |> attach_hook(:panels_params, :handle_params, &params/3)
    |> attach_hook(:panels_events, :handle_event, &event/3)
  end

  defp params(params, uri, socket) do
    path = URI.parse(uri).path

    socket =
      if path in ["/sessions", "/needs-you"], do: select(socket, params["peek"]), else: socket

    {:cont, assign(socket, :panels_uri, uri)}
  end

  @events Map.new(Foreman.Panels.__fsm__(:events), &{Atom.to_string(&1), &1})

  defp event("panels", %{"event" => event} = params, socket) when is_map_key(@events, event) do
    id = if event == "peek" && is_binary(params["id"]), do: params["id"]
    path = URI.parse(socket.assigns.panels_uri).path
    id = if path == "/sessions/#{id}", do: nil, else: id
    event = if event == "peek" && is_nil(id), do: :close, else: @events[event]
    previous_id = socket.assigns.panels.id
    socket = transition(socket, event, id)
    id = socket.assigns.panels.id

    socket =
      if path in ["/sessions", "/needs-you"] and id != previous_id do
        uri = URI.parse(socket.assigns.panels_uri)
        query = URI.decode_query(uri.query || "")
        query = if id, do: Map.put(query, "peek", id), else: Map.delete(query, "peek")
        query = URI.encode_query(query)
        push_patch(socket, to: path <> if(query == "", do: "", else: "?" <> query))
      else
        socket
      end

    {:halt, socket}
  end

  defp event("panels", _, socket), do: {:halt, socket}
  defp event(_, _, socket), do: {:cont, socket}

  defp select(%{assigns: %{panels: %{id: id}}} = socket, id), do: socket
  defp select(socket, id), do: transition(socket, if(id, do: :peek, else: :back), id)

  defp transition(socket, event, id) do
    {state, []} = Foreman.Panels.step(socket.assigns.panels.state, event, %{})
    id = if state in [:peek_open, :keys_over_peek], do: id || socket.assigns.panels.id
    assign(socket, :panels, %{state: state, id: id})
  end

  attr :socket, :any, required: true
  attr :panels, :map, required: true

  def panel(assigns) do
    assigns = assign(assigns, state: assigns.panels.state, peek_id: assigns.panels.id)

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
        :if={@state in [:peek_open, :keys_over_peek]}
        id="peek-backdrop"
        class="bb-peek-backdrop"
        phx-click={JS.dispatch("foreman:panels", detail: %{event: "outside"})}
      >
      </div>
      <section
        :if={@state in [:peek_open, :keys_over_peek]}
        id="peek-panel"
        role="dialog"
        inert={@state == :keys_over_peek}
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
            >
              <th scope="row" class="text-left font-mono font-medium py-1.5 pr-6 whitespace-nowrap">
                {binding.label}
              </th>
              <td class="py-1.5 text-foreground-softer">{binding.description}</td>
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
