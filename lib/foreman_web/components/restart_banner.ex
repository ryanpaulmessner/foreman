defmodule ForemanWeb.RestartBanner do
  @moduledoc """
  The Sessions page banner for an open restart batch (spec decisions 3 and 5).

  - Offered: one row per session with its default check, Resume <k> sessions and Dismiss.
  - Resuming: only the checked rows, each with its result, and "Resuming <i> of <k>…" in
    place of the buttons.
  - Done: the same rows, the counts and Dismiss.

  The page sends `restart-check`, `restart-resume` and `restart-dismiss`.
  """
  use ForemanWeb, :html

  attr :batch, :map, required: true

  def banner(assigns) do
    rows = assigns.batch.rows
    waiting = Enum.filter(rows, &(&1.result == "waiting"))
    offered? = assigns.batch.state == "offered"
    # After the press only the chosen rows stay (design pack, ux-critique).
    chosen = Enum.filter(rows, & &1.checked)

    assigns =
      assign(assigns,
        count: length(rows),
        checked: Enum.count(waiting, & &1.checked),
        none_can: waiting == [],
        offered?: offered?,
        shown: if(offered?, do: rows, else: chosen),
        progress: progress(chosen),
        done: counts(chosen)
      )

    ~H"""
    <section
      id="restart-banner"
      class="bb-panel mb-4"
      aria-labelledby="restart-banner-title"
      data-state={@batch.state}
    >
      <div class="flex flex-wrap items-start justify-between gap-3">
        <p id="restart-banner-title" class="font-medium">
          <.icon name="hero-arrow-path" class="size-4 align-[-2px] text-warning" />
          {sessions(@count)} ended when tmux restarted,
          <ForemanWeb.TicketDetail.timestamp at={@batch.restarted_at} />.
          <span :if={@offered? and @none_can}>None of them can resume.</span>
        </p>
        <div class="flex flex-wrap items-center gap-2">
          <button
            :if={@offered? and !@none_can}
            id="restart-resume"
            type="button"
            disabled={@checked == 0}
            phx-click="restart-resume"
            phx-disable-with="Resuming…"
            class="inline-flex whitespace-nowrap rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-foreground-primary transition-opacity hover:opacity-90 disabled:cursor-not-allowed disabled:opacity-50"
          >
            Resume {sessions(@checked)}
          </button>
          <span
            :if={@batch.state == "resuming"}
            id="restart-progress"
            role="status"
            class="inline-flex items-center gap-1.5 whitespace-nowrap text-sm text-foreground-softer"
          >
            <.icon name="hero-arrow-path" class="size-4 motion-safe:animate-spin" />
            Resuming {@progress.at} of {@progress.of}…
          </span>
          <span
            :if={@batch.state == "done"}
            id="restart-done"
            role="status"
            class="text-sm"
          >
            {@done}
          </span>
          <button
            :if={@batch.state in ["offered", "done"]}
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
          :for={row <- @shown}
          id={"restart-row-#{row.session.id}"}
          class="grid grid-cols-[1.25rem_minmax(0,1fr)] gap-x-3 gap-y-1 py-2 text-sm xl:grid-cols-[1.25rem_minmax(0,1.3fr)_minmax(0,1fr)_minmax(0,0.8fr)_minmax(0,0.7fr)_minmax(0,1.3fr)] xl:items-center"
        >
          <span class="row-span-2 flex pt-0.5 xl:row-span-1 xl:pt-0">
            <input
              :if={@offered? and row.result == "waiting"}
              type="checkbox"
              id={"restart-check-#{row.session.id}"}
              class="size-4 cursor-pointer rounded border border-base accent-primary"
              checked={row.checked}
              phx-click="restart-check"
              phx-value-id={row.session.id}
              aria-label={"Resume #{row.session.name}"}
            />
            <span
              :if={!@offered?}
              class={["mt-1.5 ml-1 size-2 rounded-full xl:mt-0", dot(row.result)]}
              aria-hidden="true"
            >
            </span>
          </span>
          <span class="flex min-w-0 items-center gap-2">
            <span class="truncate font-mono text-xs" title={row.session.name}>
              {row.session.name}
            </span>
            <span class="bb-session-kind">{kind(row.session.kind)}</span>
          </span>
          <span class="col-start-2 flex min-w-0 flex-wrap gap-x-3 gap-y-1 text-xs text-foreground-softer xl:contents">
            <span
              id={"restart-agent-#{row.session.id}"}
              class="truncate"
              title={agent(row.session)}
            >
              {agent(row.session)}
            </span>
            <span class="truncate font-mono" title={row.session.ticket}>
              {row.session.ticket || "no ticket"}
            </span>
            <%!-- What it was doing when it ended; a resumed row no longer has it. --%>
            <span class={[!@offered? && "hidden xl:block"]}>
              {if @offered?, do: doing(row.session.ended_from)}
            </span>
            <span
              :if={@offered? and note(row)}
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
            <span
              :if={!@offered?}
              id={"restart-result-#{row.session.id}"}
              class={["xl:truncate", row.result != "waiting" && "text-foreground"]}
              title={result(row)}
            >
              {result(row)}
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

  # The model text is left out when the board does not know it (a coordinator it started).
  defp agent(%{harness: harness, model: model}) when is_binary(model) and model != "",
    do: "#{harness} · #{model}"

  defp agent(%{harness: harness}), do: harness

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

  # Spec decision 5: the result of each row.
  defp result(%{result: "waiting"}), do: "Waiting"
  defp result(%{result: "starting"}), do: "Starting…"
  defp result(%{result: "resumed"}), do: "Resumed"
  defp result(%{result: "not_resumed", reason: reason}), do: "Not resumed: #{reason}"
  defp result(%{result: "unconfirmed", reason: nil}), do: "Started, not confirmed"
  defp result(%{result: "unconfirmed", reason: reason}), do: "Started, not confirmed: #{reason}"
  defp result(%{result: "skipped"}), do: "Skipped: already running"

  defp dot("waiting"), do: "border border-foreground-softer"
  defp dot("starting"), do: "bg-warning motion-safe:animate-pulse"
  defp dot("resumed"), do: "bg-success"
  defp dot("not_resumed"), do: "bg-danger"
  defp dot("unconfirmed"), do: "bg-warning"
  defp dot(_), do: "bg-foreground-softer"

  # "Resuming <i> of <k>…": <i> is the row being worked on.
  defp progress(chosen) do
    finished = Enum.count(chosen, &(&1.result not in ["waiting", "starting"]))
    %{at: min(finished + 1, length(chosen)), of: length(chosen)}
  end

  # "<k> resumed, <m> not resumed.", with skipped and not confirmed rows when there are any.
  defp counts(chosen) do
    count = fn result -> Enum.count(chosen, &(&1.result == result)) end

    parts =
      ["#{count.("resumed")} resumed"] ++
        if(count.("skipped") > 0, do: ["#{count.("skipped")} skipped"], else: []) ++
        if(count.("unconfirmed") > 0, do: ["#{count.("unconfirmed")} not confirmed"], else: []) ++
        ["#{count.("not_resumed")} not resumed"]

    Enum.join(parts, ", ") <> "."
  end
end
