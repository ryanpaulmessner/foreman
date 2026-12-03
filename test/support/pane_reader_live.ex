defmodule ForemanWeb.PaneReaderLive do
  use ForemanWeb, :live_view
  alias ForemanWeb.PaneReader

  def mount(_, %{"id" => id}, socket) do
    socket = socket |> assign(row: Foreman.AgentSessions.get(id)) |> PaneReader.init()

    socket =
      if connected?(socket),
        do: PaneReader.step(socket, {:view, %{live: true, shown: true, visible: true}}),
        else: socket

    {:ok, socket}
  end

  def handle_info(:pane_tick, socket), do: {:noreply, PaneReader.tick(socket)}

  def handle_async(:pane_capture, result, socket),
    do: {:noreply, PaneReader.captured(socket, result)}

  def handle_event("view", facts, socket) do
    {:noreply,
     PaneReader.step(
       socket,
       {:view, %{live: true, shown: facts["shown"], visible: facts["visible"]}}
     )}
  end

  def terminate(_, socket), do: PaneReader.step(socket, :closed)

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div id="reader-screen">{@shown}</div>
    </Layouts.app>
    """
  end
end
