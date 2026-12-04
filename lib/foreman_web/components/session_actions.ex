defmodule ForemanWeb.SessionActions do
  @moduledoc "Row actions shared by the Sessions tree, grid and pinned group."
  use ForemanWeb, :html

  attr :row, Foreman.AgentSession, required: true
  attr :view, :map, required: true
  attr :prefix, :string, default: ""

  def seen(assigns) do
    assigns =
      assign(
        assigns,
        :label,
        if(assigns.view.label == "Done", do: "Mark as seen", else: "Mark as not seen")
      )

    ~H"""
    <button
      :if={@view.label in ["Done", "Idle"]}
      id={"#{@prefix}seen-#{@row.id}"}
      type="button"
      class="bb-iconbtn bb-session-pin bb-session-seen"
      phx-click={if @view.label == "Done", do: "mark-seen", else: "mark-not-seen"}
      phx-value-id={@row.id}
      aria-label={@label}
      title={@label}
    >
      <.icon name={if @view.label == "Done", do: "hero-check", else: "hero-eye-slash"} class="size-4" />
    </button>
    """
  end

  attr :row, Foreman.AgentSession, required: true
  attr :view, :map, required: true
  attr :prefix, :string, default: ""

  @doc """
  Snooze (sessions-polish decision 6): only a live Working, Done or Idle row. A session that
  waits on Ryan has none; he snoozes its card.
  """
  def snooze(assigns) do
    ~H"""
    <ForemanWeb.SnoozeUI.session_menu
      :if={snoozable?(@row, @view)}
      id={@row.id}
      name={@row.name}
      prefix={@prefix}
    />
    """
  end

  defp snoozable?(row, view),
    do: is_nil(row.ended_at) and view.label in ["Working", "Done", "Idle"]

  attr :row, Foreman.AgentSession, required: true
  attr :prefix, :string, default: ""

  def pin(assigns) do
    assigns = assign(assigns, :label, if(assigns.row.pinned_at, do: "Unpin", else: "Pin"))

    ~H"""
    <button
      id={"#{@prefix}pin-#{@row.id}"}
      type="button"
      class={["bb-iconbtn bb-session-pin", @row.pinned_at != nil && "bb-session-pin-pinned"]}
      phx-click={if @row.pinned_at, do: "unpin", else: "pin"}
      phx-value-id={@row.id}
      aria-label={@label}
      title={@label}
      aria-pressed={to_string(@row.pinned_at != nil)}
    >
      <.icon
        name={if @row.pinned_at, do: "hero-bookmark-solid", else: "hero-bookmark"}
        class="size-4"
      />
    </button>
    """
  end
end
