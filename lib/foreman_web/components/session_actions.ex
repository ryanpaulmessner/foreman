defmodule ForemanWeb.SessionActions do
  @moduledoc "Row actions shared by the Sessions tree, grid and pinned group."
  use ForemanWeb, :html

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
