defmodule ForemanWeb.SessionSeen do
  @moduledoc "Runs the output-tab and peek dwell in their LiveViews; timer tokens reject old visits."
  import Phoenix.Component, only: [assign: 2, assign: 3]
  alias Foreman.{AgentSessions, SessionSeen, SessionSeenDwell}

  def init(socket),
    do:
      assign(socket,
        seen_dwell: SessionSeenDwell.__fsm__(:initial),
        seen_timer: nil,
        seen_session_id: nil,
        focused: false
      )

  def view(socket) do
    view(socket, socket.assigns.connected and socket.assigns.tab == :output)
  end

  def view(socket, shown?) do
    id = socket.assigns.row && socket.assigns.row.id

    socket =
      if id == socket.assigns.seen_session_id do
        socket
      else
        socket
        |> step({:view, %{shown: false, visible: false, focused: false}})
        |> assign(:seen_session_id, id)
      end

    view = %{
      shown: shown? and socket.assigns.row != nil,
      visible: socket.assigns.visible,
      focused: socket.assigns.focused
    }

    step(socket, {:view, view})
  end

  def elapsed(%{assigns: %{seen_timer: {token, _, deadline}}} = socket, token) do
    if System.monotonic_time(:millisecond) >= deadline, do: step(socket, :elapsed), else: socket
  end

  def elapsed(socket, _), do: socket

  defp step(socket, event) do
    {state, effects} = SessionSeenDwell.step(socket.assigns.seen_dwell, event, %{})
    Enum.reduce(effects, assign(socket, :seen_dwell, state), &effect/2)
  end

  defp effect({:timer, :dwell}, socket) do
    token = make_ref()
    deadline = System.monotonic_time(:millisecond) + 2_000
    timer = Process.send_after(self(), {:seen_dwell, token}, 2_000)
    assign(socket, :seen_timer, {token, timer, deadline})
  end

  defp effect({:cancel, :dwell}, socket) do
    if socket.assigns.seen_timer do
      {_, timer, _} = socket.assigns.seen_timer
      Process.cancel_timer(timer)
    end

    assign(socket, :seen_timer, nil)
  end

  defp effect({:seen, :session}, socket) do
    if SessionSeen.seen?(nil, [], %{}, socket.assigns.seen_dwell == :watching, 0),
      do: AgentSessions.mark_seen(socket.assigns.row.id)

    socket
  end
end
