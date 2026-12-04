defmodule ForemanWeb.RestartBanner do
  @moduledoc """
  The Sessions page banner for an open restart batch (spec decision 3, the offered states):
  one row per session with its default check, Resume (off until the resume ticket) and
  Dismiss. The page sends `restart-check` and `restart-dismiss`.
  """
  use ForemanWeb, :html

  attr :batch, :map, required: true

  def banner(assigns) do
    rows = assigns.batch.rows
    waiting = Enum.filter(rows, &(&1.result == "waiting"))

    assigns =
      assign(assigns,
        count: length(rows),
        checked: Enum.count(waiting, & &1.checked),
        none_can: waiting == []
      )

    ~H"""
    <section
      id="restart-banner"
      class="bb-panel mb-4"
      aria-labelledby="restart-banner-title"
    >
      <div class="flex flex-wrap items-start justify-between gap-3">
        <p id="restart-banner-title" class="font-medium">
          <.icon name="hero-arrow-path" class="size-4 align-[-2px] text-warning" />
          {sessions(@count)} ended when tmux restarted,
          <ForemanWeb.TicketDetail.timestamp at={@batch.restarted_at} />.
          <span :if={@none_can}>None of them can resume.</span>
        </p>
        <div class="flex flex-wrap items-center gap-2">
          <span
            :if={!@none_can}
            id="restart-resume-off"
            class="text-xs text-foreground-softer"
          >
            Off for now: use Resume on each session.
          </span>
          <button
            :if={!@none_can}
            id="restart-resume"
            type="button"
            disabled
            title="Off for now: use Resume on each session."
            aria-describedby="restart-resume-off"
            class="inline-flex whitespace-nowrap rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-foreground-primary disabled:cursor-not-allowed disabled:opacity-50"
          >
            Resume {sessions(@checked)}
          </button>
          <button
            id="restart-dismiss"
            type="button"
            class="bb-tbtn"
            phx-click="restart-dismiss"
            phx-disable-with="Dismissing…"
          >
            Dismiss
          </button>
        </div>
      </div>
      <ul id="restart-rows" class="mt-3 divide-y divide-base border-t border-base">
        <li
          :for={row <- @batch.rows}
          id={"restart-row-#{row.session.id}"}
          class="grid grid-cols-[1.25rem_minmax(0,1fr)] gap-x-3 gap-y-1 py-2 text-sm xl:grid-cols-[1.25rem_minmax(0,1.3fr)_minmax(0,1fr)_minmax(0,0.8fr)_minmax(0,0.7fr)_minmax(0,1.3fr)] xl:items-center"
        >
          <span class="row-span-2 flex pt-0.5 xl:row-span-1 xl:pt-0">
            <input
              :if={row.result == "waiting"}
              type="checkbox"
              id={"restart-check-#{row.session.id}"}
              class="size-4 cursor-pointer rounded border border-base accent-primary"
              checked={row.checked}
              phx-click="restart-check"
              phx-value-id={row.session.id}
              aria-label={"Resume #{row.session.name}"}
            />
          </span>
          <span class="flex min-w-0 items-center gap-2">
            <span class="truncate font-mono text-xs" title={row.session.name}>
              {row.session.name}
            </span>
            <span class="bb-session-kind">{kind(row.session.kind)}</span>
          </span>
          <span class="col-start-2 flex min-w-0 flex-wrap gap-x-3 gap-y-1 text-xs text-foreground-softer xl:contents">
            <span
              class="truncate"
              title={"#{row.session.harness} · #{row.session.model}"}
            >
              {row.session.harness} · {row.session.model || "model unknown"}
            </span>
            <span class="truncate font-mono" title={row.session.ticket}>
              {row.session.ticket || "no ticket"}
            </span>
            <span>{doing(row.session.ended_from)}</span>
            <span
              :if={note(row)}
              id={"restart-note-#{row.session.id}"}
              class={[
                "xl:truncate",
                row.result == "not_resumed" && "text-foreground"
              ]}
              title={note(row)}
            >
              <.icon
                :if={row.result == "not_resumed"}
                name="hero-no-symbol"
                class="size-3.5 align-[-3px] text-warning"
              />
              {note(row)}
            </span>
          </span>
        </li>
      </ul>
    </section>
    """
  end

  defp sessions(1), do: "1 session"
  defp sessions(n), do: "#{n} sessions"

  defp kind("main_coordinator"), do: "main"
  defp kind("epic_coordinator"), do: "epic"
  defp kind(_), do: "build"

  defp doing("working"), do: "Working"
  defp doing("idle"), do: "Idle"
  defp doing("starting"), do: "Starting"
  defp doing("waiting." <> _), do: "Waiting on you"
  defp doing(_), do: "—"

  defp note(%{result: "not_resumed", reason: reason}), do: reason
  defp note(%{checked: false, reason: "paid_model"}), do: "not checked: paid model"
  defp note(%{checked: false, reason: "idle"}), do: "not checked: idle for more than 24 h"
  defp note(%{reason: "paid_model"}), do: "paid model"
  defp note(%{reason: "idle"}), do: "idle for more than 24 h"
  defp note(_), do: nil
end
