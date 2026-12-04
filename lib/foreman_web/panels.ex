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
    id = if path in ["/sessions", "/needs-you"], do: params["peek"]
    {:cont, socket |> assign(:panels_uri, uri) |> select(id)}
  end

  @events Map.new(Foreman.Panels.__fsm__(:events), &{Atom.to_string(&1), &1})

  defp event("panels", %{"event" => event} = params, socket) when is_map_key(@events, event) do
    id = if event == "peek" && is_binary(params["id"]), do: params["id"]
    path = URI.parse(socket.assigns.panels_uri).path
    id = if path == "/sessions/#{id}", do: nil, else: id
    event = if event == "peek" && is_nil(id), do: :close, else: @events[event]
    socket = transition(socket, event, id)

    socket =
      if path in ["/sessions", "/needs-you"] do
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

  defp select(socket, id), do: transition(socket, if(id, do: :peek, else: :back), id)

  defp transition(socket, event, id) do
    {state, []} = Foreman.Panels.step(socket.assigns.panels.state, event, %{})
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
    >
      <div
        :if={@state == :peek_open}
        id="peek-backdrop"
        class="bb-peek-backdrop"
        phx-click={JS.dispatch("foreman:panels", detail: %{event: "outside"})}
      >
      </div>
      <section
        :if={@state == :peek_open}
        id="peek-panel"
        role="dialog"
        aria-modal="true"
        aria-labelledby="peek-heading"
        tabindex="-1"
        class="bb-peek-panel"
      >
        {live_render(@socket, ForemanWeb.PeekLive,
          id: "peek-session-#{@peek_id}",
          session: %{"id" => @peek_id}
        )}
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
