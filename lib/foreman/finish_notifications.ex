defmodule Foreman.FinishNotifications do
  @moduledoc """
  The session finish path beside the card path (sessions-polish decision 8). When a
  session becomes Done and is still Done 5 s later, it sends one notification: title
  "<session> finished", body "<project> · <ticket or kind>". It is sent for coordinators,
  and for a build only when its coordinator is not live.

  Channels: the macOS notification through `Foreman.OsNotifications.post/2` (no click
  action; `board.os_notifications` and the platform rule still apply), and the browser
  notification, which reads `browser/1` and opens the session page on a click.

  Each finish is decided once by `Foreman.FinishNotification` and stored under its key,
  the session and its finish time, so a reload or a board restart sends none again. A
  snoozed session waits for its wake; the 5 s then count from the wake. A finish that
  became Done longer ago than `:recent` (2 min) when it is decided is skipped, so a
  deploy or a long stop does not send old finishes. `board.finish_notifications = false`
  skips every finish.

  Runs on the worker node, not in the monitor tick: it writes only its own table and
  takes no lock on the session row. Events start a scan; a periodic scan catches missed
  ones. Options: `:now` (clock), `:delay` and `:recent` (ms), `:timer` (schedules the
  check), `:runner`, `:platform`, `:enabled`, `:os_enabled`, `:interval`, `:subscribe`.
  """
  use GenServer
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, FinishNotification, FinishNotificationRecord, Repo}

  @delay 5_000
  @recent 120_000
  @interval 15_000
  @browser_window 600
  @coordinators ~w(main_coordinator epic_coordinator)

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @impl true
  def init(opts) do
    if Keyword.get(opts, :subscribe, true), do: Foreman.Events.subscribe()

    state = %{
      now: Keyword.get(opts, :now, &DateTime.utc_now/0),
      delay: Keyword.get(opts, :delay, @delay),
      recent: Keyword.get(opts, :recent, @recent),
      timer: Keyword.get(opts, :timer, &Process.send_after(self(), :check, &1)),
      runner: Keyword.get(opts, :runner, &System.cmd/3),
      platform: Keyword.get(opts, :platform, :os.type()),
      enabled: Keyword.get(opts, :enabled),
      os_enabled: Keyword.get(opts, :os_enabled),
      interval: Keyword.get(opts, :interval, @interval),
      scheduled: MapSet.new()
    }

    schedule(state)
    send(self(), :check)
    {:ok, state}
  end

  @impl true
  def handle_info({:notification, :foreman_events, %{"kind" => "sessions_changed"}}, state),
    do: {:noreply, scan(state)}

  # A fired timer may find its finish a little early; forgetting the timers lets the scan
  # set a new one. A second timer for a finish only costs a scan.
  def handle_info(:check, state), do: {:noreply, scan(%{state | scheduled: MapSet.new()})}

  def handle_info(:tick, state) do
    schedule(state)
    {:noreply, scan(state)}
  end

  def handle_info(_, state), do: {:noreply, state}

  defp schedule(%{interval: :infinity}), do: :ok
  defp schedule(%{interval: ms}), do: Process.send_after(self(), :tick, ms)

  defp scan(state) do
    now = state.now.()

    scheduled =
      Enum.reduce(candidates(), MapSet.new(), fn row, scheduled ->
        key = {row.id, row.finished_at}

        # A snoozed session waits for its wake, which broadcasts and rescans.
        if Foreman.Snoozes.session_until(row.id) do
          scheduled
        else
          due = DateTime.add(became_done(row), state.delay, :millisecond)

          if DateTime.compare(now, due) == :lt do
            # One timer per waiting finish; a rescan before it fires does not add another.
            unless MapSet.member?(state.scheduled, key),
              do: state.timer.(DateTime.diff(due, now, :millisecond) + 1)

            MapSet.put(scheduled, key)
          else
            decide(row.id, row.finished_at, now, state)
            scheduled
          end
        end
      end)

    %{state | scheduled: scheduled}
  end

  # Live idle sessions whose finish has no decision yet. A seen finish is a candidate
  # too, so it is skipped for good and "Mark as not seen" later sends nothing.
  defp candidates do
    Repo.all(
      from s in AgentSession,
        left_join: n in FinishNotificationRecord,
        on: n.session_id == s.id and n.finished_at == s.finished_at,
        where:
          is_nil(s.ended_at) and s.state == "idle" and not is_nil(s.finished_at) and
            is_nil(n.id)
    )
  end

  # A session that finished while snoozed becomes Done when it wakes (decision 6).
  defp became_done(row) do
    case Foreman.Snoozes.session_woke_at(row.id) do
      %DateTime{} = woke -> Enum.max([row.finished_at, woke], DateTime)
      nil -> row.finished_at
    end
  end

  # Reads the stored state again: still Done, not seen, not snoozed.
  defp decide(id, finished_at, now, state) do
    with %AgentSession{finished_at: ^finished_at} = row <- AgentSessions.get(id) do
      facts = AgentSessions.label_facts(row)

      data = %{
        snoozed: not is_nil(facts.session_snoozed_until),
        done: ForemanWeb.SessionState.view(facts, now).label == "Done",
        eligible: eligible?(row),
        enabled: switched_on?(state),
        recent: DateTime.diff(now, became_done(row), :millisecond) <= state.recent
      }

      case FinishNotification.step(:waiting, :due, data) do
        {:notified, effects} -> save(row, "notified", now, effects, state)
        {:skipped, effects} -> save(row, "skipped", now, effects, state)
        {:waiting, []} -> :ok
      end
    end
  end

  defp save(row, stored, now, effects, state) do
    {title, body} = message(row)

    {count, _} =
      Repo.insert_all(
        FinishNotificationRecord,
        [
          %{
            session_id: row.id,
            finished_at: row.finished_at,
            state: stored,
            title: title,
            body: body,
            decided_at: now
          }
        ],
        on_conflict: :nothing,
        conflict_target: [:session_id, :finished_at]
      )

    if count == 1 and {:post, :notification} in effects do
      if state.platform == {:unix, :darwin} and os_switched_on?(state),
        do: Foreman.OsNotifications.post(state.runner, {title, body})

      # Open tabs refresh and pick the browser notification up from `browser/1`.
      Foreman.Events.broadcast(:sessions_changed, row.id)
    end
  end

  defp eligible?(%AgentSession{kind: kind}) when kind in @coordinators, do: true

  defp eligible?(%AgentSession{kind: "build"} = row) do
    not match?(%AgentSession{ended_at: nil}, AgentSessions.coordinator(row))
  end

  defp eligible?(_), do: false

  defp switched_on?(%{enabled: nil}), do: enabled?(Foreman.RuntimeState.config())
  defp switched_on?(%{enabled: enabled}), do: enabled

  defp os_switched_on?(%{os_enabled: nil}),
    do: Foreman.OsNotifications.enabled?(Foreman.RuntimeState.config())

  defp os_switched_on?(%{os_enabled: enabled}), do: enabled

  @doc "Whether `board.finish_notifications` allows finish notifications (default true)."
  def enabled?(%{config: %{"board" => %{"finish_notifications" => false}}}), do: false
  def enabled?(_), do: true

  @doc ~S(The notification's `{title, body}`: "<session> finished", "<project> · <ticket or kind>".)
  def message(%{name: name, project: project, ticket: ticket, kind: kind}) do
    detail = if ticket in [nil, ""], do: kind_text(kind), else: ticket
    body = if project in [nil, ""], do: detail, else: project <> " · " <> detail
    {name <> " finished", body}
  end

  defp kind_text("main_coordinator"), do: "main coordinator"
  defp kind_text("epic_coordinator"), do: "epic coordinator"
  defp kind_text(kind), do: kind

  @doc """
  The browser channel: finish notifications sent in the last 10 minutes whose finish is
  still unseen, with a durable id for the browser's ledger and the session page to open.
  """
  def browser(now \\ DateTime.utc_now()) do
    since = DateTime.add(now, -@browser_window)

    Repo.all(
      from n in FinishNotificationRecord,
        join: s in AgentSession,
        on: s.id == n.session_id and s.finished_at == n.finished_at,
        where:
          n.state == "notified" and n.decided_at >= ^since and is_nil(s.ended_at) and
            (is_nil(s.seen_at) or s.seen_at < s.finished_at),
        order_by: [asc: n.decided_at, asc: n.id],
        select: n
    )
    |> Enum.map(fn n ->
      %{
        id: "session:#{n.session_id}:finish:#{DateTime.to_unix(n.finished_at, :microsecond)}",
        title: n.title,
        body: n.body,
        url: "/sessions/#{n.session_id}"
      }
    end)
  end
end
