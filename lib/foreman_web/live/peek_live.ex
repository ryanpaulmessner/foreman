defmodule ForemanWeb.PeekLive do
  @moduledoc "One peek target per process; replacement mounts a fresh reader."
  use ForemanWeb, :live_view
  alias Foreman.{AgentSessions, SessionCaptures, SessionControls}
  alias ForemanWeb.{AnsiHtml, PaneReader, SessionState}
  alias Fluxon.Components.Button
  import ForemanWeb.TicketDetail, only: [timestamp: 1]

  def mount(_, %{"id" => id}, socket) do
    if connected?(socket), do: Foreman.Events.subscribe()

    {:ok,
     socket
     |> PaneReader.init()
     |> ForemanWeb.SessionSeen.init()
     |> assign(session_id: id, visible: false, focus_result: nil)
     |> refresh()}
  end

  defp refresh(socket) do
    row = AgentSessions.get(socket.assigns.session_id)
    parent = row && AgentSessions.get(row.parent_id)

    assign(socket,
      row: row,
      parent: parent,
      state: row && SessionState.view(AgentSessions.label_facts(row)),
      kind: row && String.replace(row.kind, "_", " "),
      saved: row && row.ended_at && SessionCaptures.get(row.id)
    )
  end

  def handle_info(:pane_tick, socket), do: {:noreply, PaneReader.tick(socket)}

  def handle_info({:seen_dwell, token}, socket),
    do: {:noreply, ForemanWeb.SessionSeen.elapsed(socket, token)}

  def handle_info({:notification, :foreman_events, _}, socket),
    do: {:noreply, socket |> refresh() |> view_pane()}

  def handle_async(:pane_capture, result, socket),
    do: {:noreply, PaneReader.captured(socket, result)}

  def handle_event("peek-visibility", %{"visible" => visible} = params, socket)
      when is_boolean(visible),
      do:
        {:noreply,
         socket
         |> assign(visible: visible, focused: params["focused"] == true)
         |> view_pane()}

  def handle_event("retry-output", _, socket), do: {:noreply, PaneReader.step(socket, :retry)}

  def handle_event("focus", _, socket) do
    row = AgentSessions.get(socket.assigns.session_id)

    result =
      SessionControls.run(
        row,
        :focus,
        %{},
        Application.get_env(:foreman, :session_controls_tmux, [])
      )

    message =
      case result do
        :ok -> nil
        {:ok, :no_client} -> "No terminal client is attached."
        _ -> "Could not focus the terminal. Open the session for details."
      end

    {:noreply, socket |> assign(:focus_result, message) |> refresh()}
  end

  defp view_pane(socket) do
    row = socket.assigns.row

    socket
    |> PaneReader.step(
      {:view,
       %{
         live: row != nil && is_nil(row.ended_at),
         shown: row != nil,
         visible: socket.assigns.visible
       }}
    )
    |> ForemanWeb.SessionSeen.view(connected?(socket))
  end

  def terminate(_, socket), do: PaneReader.step(socket, :closed)

  @end_reasons %{
    "stopped" => ". You pressed Stop.",
    "exited" => ". The agent exited.",
    "pane_gone" => ". The pane closed.",
    "restart" => ", when tmux restarted."
  }
  @saved_lines %{
    "exit" => ", when the pane closed",
    "poll" => " from the last check",
    "stop" => ", when you pressed Stop",
    "park" => ", when the session was parked"
  }

  def render(assigns) do
    assigns =
      assign(assigns,
        end_reason: assigns.row && Map.get(@end_reasons, assigns.row.end_reason, "."),
        saved_line: assigns.saved && @saved_lines[assigns.saved.reason]
      )

    assigns =
      assign(
        assigns,
        :focus,
        assigns.row &&
          Keyword.get(
            SessionControls.controls(assigns.row,
              tmux: if(assigns.reader in [:tmux_error, :retrying], do: :tmux_error, else: :live)
            ),
            :focus
          )
      )

    ~H"""
    <div id="peek-reader" phx-hook="PeekOutput" class="h-full flex flex-col min-w-0">
      <header class="bb-peek-header">
        <%= if @row do %>
          <SessionState.badge
            id="peek-state"
            view={if @row.ended_at, do: %{@state | second: nil}, else: @state}
          />
          <div class="bb-peek-identity">
            <h2 id="peek-heading" class="font-mono font-semibold truncate" title={@row.name}>
              {@row.name}
            </h2>
            <span id="peek-context" class="text-xs text-foreground-softer">
              {@kind}<span :if={@row.kind == "build" && @parent}> · from {@parent.name}</span>
            </span>
          </div>
          <p :if={@row.ended_at} id="peek-ended" class="bb-peek-status text-xs text-foreground-softer">
            {if @row.state == "parked", do: "Parked", else: "Ended"}
            <.timestamp at={@row.ended_at} />{@end_reason}
          </p>
        <% else %>
          <h2 id="peek-heading">This session is not on the board.</h2>
        <% end %>
        <div class="bb-peek-actions">
          <Button.button
            :if={@row}
            id="peek-open-page"
            navigate={"/sessions/#{@row.id}"}
            size="sm"
            variant="outline"
          >
            Open page
          </Button.button>
          <Button.button
            :if={@row}
            id="peek-focus"
            size="sm"
            variant="outline"
            disabled={@focus != :on}
            title={if is_tuple(@focus), do: elem(@focus, 1)}
            phx-click="focus"
          >
            Focus terminal
          </Button.button>
          <button
            id="peek-close"
            class="bb-iconbtn"
            type="button"
            title="Close peek"
            aria-label="Close peek"
            phx-click={JS.dispatch("foreman:panels", detail: %{event: "close"})}
          >
            <.icon name="hero-x-mark" class="size-4" />
          </button>
        </div>
        <p :if={@focus_result} id="peek-focus-result" role="status" class="bb-peek-feedback text-xs">
          {@focus_result}
        </p>
      </header>
      <section
        :if={@row}
        id="peek-output"
        class={["bb-term flex-1 min-h-0", @reader in [:tmux_error, :retrying] && "bb-term-stale"]}
      >
        <%= if is_nil(@row.ended_at) do %>
          <div :if={@reader in [:tmux_error, :retrying]} id="peek-output-error" class="bb-term-head">
            <span>Cannot read the terminal: tmux does not answer.</span>
            <span :if={@shown}>Old output</span>
            <span :if={@retry_result}>{@retry_result}</span>
            <button id="peek-output-retry" class="bb-term-btn" phx-click="retry-output">
              Try again now
            </button>
          </div>
          <%= cond do %>
            <% is_nil(@shown) && @reader not in [:tmux_error, :retrying] -> %>
              <div id="peek-output-loading" class="bb-term-pad" aria-busy="true">
                <p class="bb-term-note">Reading the terminal…</p>
                <span
                  :for={width <- [80, 64, 72, 40, 90, 55]}
                  class="bb-skel bb-term-skel"
                  style={"width: #{width}%"}
                >
                </span>
              </div>
            <% is_nil(@shown) -> %>
            <% AnsiHtml.blank?(@shown) -> %>
              <p id="peek-output-empty" class="bb-term-pad bb-term-note">No output yet.</p>
            <% true -> %>
              <pre id="peek-output-body" class="bb-term-body" tabindex="0" aria-label="Recent output">{AnsiHtml.to_html(@shown)}</pre>
          <% end %>
        <% else %>
          <%= if @saved && !AnsiHtml.blank?(@saved.output) do %>
            <div id="peek-output-head" class="bb-term-head">
              Saved <.timestamp at={@saved.captured_at} />{@saved_line}
            </div>
            <pre id="peek-output-body" class="bb-term-body" tabindex="0" aria-label="Recent output">{AnsiHtml.to_html(@saved.output)}</pre>
          <% else %>
            <p id="peek-output-empty" class="bb-term-pad bb-term-note">
              No output was saved for this session.
            </p>
          <% end %>
        <% end %>
      </section>
    </div>
    """
  end
end
