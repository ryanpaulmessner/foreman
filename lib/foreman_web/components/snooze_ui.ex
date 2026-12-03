defmodule ForemanWeb.SnoozeUI do
  @moduledoc "Shared snooze controls and clock labels in the board timezone."
  use ForemanWeb, :html

  def timezone, do: Foreman.Snoozes.timezone()

  def clock(at, zone \\ timezone()),
    do: at |> DateTime.shift_zone!(zone) |> Calendar.strftime("%H:%M")

  attr :at, :any, required: true

  def time(assigns) do
    ~H"""
    <time
      datetime={DateTime.to_iso8601(@at)}
      title={Calendar.strftime(DateTime.shift_zone!(@at, timezone()), "%A, %B %-d, %Y at %H:%M %Z")}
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
          <span>{choice.label}</span><span class="text-foreground-softer"><.time at={choice.until} /></span>
        </button>
      </div>
    </details>
    """
  end
end
