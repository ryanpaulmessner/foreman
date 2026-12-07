defmodule ForemanWeb.SnoozeUI do
  @moduledoc "Shared snooze controls and clock labels in the board timezone."
  use ForemanWeb, :html

  def timezone, do: Foreman.Snoozes.timezone()

  def clock(at, zone \\ timezone()),
    do: at |> DateTime.shift_zone!(zone) |> Calendar.strftime("%H:%M")

  @doc "The full time for a hover title, such as `Monday, December 7, 2026 at 09:04 CST`."
  def full_time(at, zone \\ timezone()),
    do: at |> DateTime.shift_zone!(zone) |> Calendar.strftime("%A, %B %-d, %Y at %H:%M %Z")

  attr :at, :any, required: true

  def time(assigns) do
    ~H"""
    <time
      datetime={DateTime.to_iso8601(@at)}
      title={full_time(@at)}
    >
      {clock(@at)}
    </time>
    """
  end

  attr :id, :string, required: true
  attr :placement, :atom, values: [:top, :bottom], default: :bottom

  def menu(assigns) do
    assigns = assign(assigns, :choices, Foreman.Snoozes.choices(DateTime.utc_now(), timezone()))

    ~H"""
    <details
      id={"snooze-menu-" <> @id}
      class="relative shrink-0"
      phx-mounted={JS.ignore_attributes("open")}
    >
      <summary class="bb-tbtn cursor-pointer list-none" title="Snooze card" aria-label="Snooze card">
        <.icon name="hero-clock" class="size-3.5" /> Snooze
      </summary>
      <div class={[
        "absolute right-0 z-30 w-56 rounded-lg border border-base bg-base p-1 shadow-lg",
        if(@placement == :top, do: "bottom-full mb-2", else: "mt-2")
      ]}>
        <button
          :for={choice <- @choices}
          id={"snooze-#{choice.key}-#{@id}"}
          type="button"
          phx-click="snooze-card"
          phx-value-id={@id}
          phx-value-preset={choice.key}
          class="flex w-full cursor-pointer items-center justify-between rounded-md px-3 py-2 text-sm hover:bg-sunken focus-visible:outline-2 focus-visible:outline-primary"
        >
          <.choice choice={choice} />
        </button>
      </div>
    </details>
    """
  end

  attr :choice, :map, required: true

  defp choice(assigns) do
    ~H"""
    <span>{@choice.label}</span><span class="text-foreground-softer"><.time at={@choice.until} /></span>
    """
  end

  attr :id, :string, required: true, doc: "the session id"
  attr :name, :string, required: true, doc: "the session name, for the accessible name"
  attr :prefix, :string, default: ""

  @doc """
  The session row's Snooze action (sessions-polish decision 6): an icon button at the row's
  right end with the card menu's three choices. The menu is fixed-positioned, so the
  Sessions panel does not clip it.
  """
  def session_menu(assigns) do
    assigns = assign(assigns, :choices, Foreman.Snoozes.choices(DateTime.utc_now(), timezone()))

    ~H"""
    <Fluxon.Components.Dropdown.dropdown
      id={"#{@prefix}snooze-session-#{@id}"}
      placement="bottom-end"
      container_class="bb-session-snooze"
      class="w-56"
    >
      <:toggle class="bb-iconbtn">
        <span class="inline-flex size-full items-center justify-center" title="Snooze">
          <span class="sr-only">Snooze {@name}</span>
          <.icon name="hero-clock" class="size-4" />
        </span>
      </:toggle>
      <Fluxon.Components.Dropdown.dropdown_button
        :for={choice <- @choices}
        id={"#{@prefix}snooze-#{choice.key}-#{@id}"}
        phx-click="snooze-session"
        phx-value-id={@id}
        phx-value-preset={choice.key}
      >
        <span class="flex w-full items-center justify-between gap-6">
          <.choice choice={choice} />
        </span>
      </Fluxon.Components.Dropdown.dropdown_button>
    </Fluxon.Components.Dropdown.dropdown>
    """
  end
end
