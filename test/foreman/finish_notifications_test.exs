defmodule Foreman.FinishNotificationsTest do
  @moduledoc "The session finish path (sessions-polish decision 8), with a fake sender and clock."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, FinishNotificationRecord, FinishNotifications, Sessions, Snoozes}

  @now ~U[2026-12-03 20:00:00.000000Z]

  setup do
    clock = start_supervised!({Agent, fn -> @now end}, id: :clock)
    %{clock: clock}
  end

  defp at(clock, seconds), do: Agent.update(clock, fn _ -> DateTime.add(@now, seconds) end)

  defp start(clock, opts \\ []) do
    test = self()

    runner = fn cmd, args, _opts ->
      send(test, {:ran, cmd, args})
      {"", 0}
    end

    pid =
      start_supervised!(
        {FinishNotifications,
         Keyword.merge(
           [
             runner: runner,
             platform: {:unix, :darwin},
             subscribe: false,
             interval: :infinity,
             enabled: true,
             os_enabled: true,
             now: fn -> Agent.get(clock, & &1) end,
             timer: &send(test, {:timer, &1})
           ],
           opts
         )}
      )

    _ = :sys.get_state(pid)
    pid
  end

  defp check(pid) do
    send(pid, :check)
    _ = :sys.get_state(pid)
  end

  defp done(attrs, finish \\ @now) do
    row = agent_session(attrs)

    row
    |> Ecto.Changeset.change(state: "idle", state_at: finish, finished_at: finish)
    |> Repo.update!()
  end

  defp coordinator(attrs \\ []),
    do:
      Keyword.merge(
        [name: "sessions-attention", kind: "epic_coordinator", project: "foreman"],
        attrs
      )

  defp sent do
    receive do
      {:ran, "osascript", args} -> [Enum.take(args, -2) | sent()]
    after
      30 -> []
    end
  end

  test "a coordinator that becomes Done in the monitor tick sends one notification on each channel after 5 s",
       %{clock: clock} do
    {:ok, row} =
      AgentSessions.create(%{
        name: "coordinator",
        kind: "main_coordinator",
        harness: "claude",
        tmux_server: "default",
        pane_id: "%1",
        last_seen_at: @now
      })

    history = tick(%{}, "⠋ Example", "1", @now)
    history = tick(history, "✳ Example", "2", DateTime.add(@now, 3))
    tick(history, "✳ Example", "2", DateTime.add(@now, 6))
    finished = DateTime.add(@now, 6)
    assert AgentSessions.get(row.id).finished_at == finished

    at(clock, 6)
    pid = start(clock)
    assert_received {:timer, 5001}
    at(clock, 10)
    check(pid)
    assert sent() == []
    assert FinishNotifications.browser(DateTime.add(@now, 10)) == []

    at(clock, 11)
    check(pid)
    assert sent() == [["coordinator finished", "main coordinator"]]

    assert [%{title: "coordinator finished", body: "main coordinator", url: url, id: id}] =
             FinishNotifications.browser(DateTime.add(@now, 11))

    assert url == "/sessions/#{row.id}"
    assert id == "session:#{row.id}:finish:#{DateTime.to_unix(finished, :microsecond)}"

    check(pid)
    send(pid, {:notification, :foreman_events, %{"kind" => "sessions_changed", "key" => row.id}})
    _ = :sys.get_state(pid)
    assert sent() == []
  end

  test "title and body name the session, its project and its ticket or kind", %{clock: clock} do
    done(coordinator(ticket: "fm-2a4"))
    done(name: "card-snooze", project: "foreman", ticket: "fm-2a4.5")
    done(name: "coordinator", kind: "main_coordinator")
    done(coordinator(name: "release"))
    at(clock, 5)
    start(clock)

    assert Enum.sort(sent()) == [
             ["card-snooze finished", "foreman · fm-2a4.5"],
             ["coordinator finished", "main coordinator"],
             ["release finished", "foreman · epic coordinator"],
             ["sessions-attention finished", "foreman · fm-2a4"]
           ]

    assert length(FinishNotifications.browser(DateTime.add(@now, 5))) == 4
  end

  test "a coordinator seen within the 5 s sends none, even if marked not seen later",
       %{clock: clock} do
    row = done(coordinator())
    pid = start(clock)
    {:ok, _} = AgentSessions.mark_seen(row.id, now: DateTime.add(@now, 3))
    at(clock, 5)
    check(pid)
    assert sent() == []
    assert %{state: "skipped"} = Repo.get_by!(FinishNotificationRecord, session_id: row.id)

    {:ok, _} = AgentSessions.mark_not_seen(row.id)
    check(pid)
    assert sent() == []
    assert FinishNotifications.browser(DateTime.add(@now, 5)) == []
  end

  test "a session that is Working again at 5 s sends none", %{clock: clock} do
    row = done(coordinator())
    pid = start(clock)
    row |> Ecto.Changeset.change(state: "working") |> Repo.update!()
    at(clock, 5)
    check(pid)
    assert sent() == []
  end

  test "a build with a live coordinator sends none; one whose coordinator ended sends one",
       %{clock: clock} do
    live = agent_session(coordinator())
    ended = agent_session(coordinator(name: "release", ended_at: DateTime.add(@now, -60)))
    _quiet = done(name: "quiet-build", parent_id: live.id, project: "foreman", ticket: "fm-1")
    _alone = done(name: "orphan", parent_id: ended.id, project: "foreman", ticket: "fm-2")
    _root = done(name: "no-parent", project: "foreman", ticket: "fm-3")
    at(clock, 5)
    start(clock)

    assert Enum.sort(sent()) == [
             ["no-parent finished", "foreman · fm-3"],
             ["orphan finished", "foreman · fm-2"]
           ]
  end

  test "a snoozed session sends none; when it wakes Done it sends one, 5 s after the wake",
       %{clock: clock} do
    row = done(coordinator())
    {:ok, _} = Snoozes.put("session", row.id, DateTime.add(@now, 3600), now: @now)
    at(clock, 60)
    pid = start(clock)
    assert sent() == []
    refute_received {:timer, _}
    refute Repo.get_by(FinishNotificationRecord, session_id: row.id)

    woke = DateTime.add(@now, 600)
    {:ok, _} = Snoozes.wake("session", row.id, :wake, now: woke)
    at(clock, 600)
    check(pid)
    assert_received {:timer, 5001}
    assert sent() == []
    at(clock, 605)
    check(pid)
    assert sent() == [["sessions-attention finished", "foreman · epic coordinator"]]
  end

  test "a session snoozed during the 5 s waits for its wake", %{clock: clock} do
    row = done(coordinator())
    pid = start(clock)
    {:ok, _} = Snoozes.put("session", row.id, DateTime.add(@now, 3600), now: @now)
    at(clock, 5)
    check(pid)
    assert sent() == []
    refute Repo.get_by(FinishNotificationRecord, session_id: row.id)
  end

  test "a reload and a board restart send none again for the same finish", %{clock: clock} do
    row = done(coordinator())
    at(clock, 5)
    pid = start(clock)
    assert length(sent()) == 1
    check(pid)
    stop_supervised!(FinishNotifications)
    restarted = start(clock)
    check(restarted)
    assert sent() == []
    assert Repo.aggregate(FinishNotificationRecord, :count) == 1

    # The browser keeps the same durable id, so its ledger sends it once.
    [first] = FinishNotifications.browser(DateTime.add(@now, 5))
    assert [^first] = FinishNotifications.browser(DateTime.add(@now, 6))

    # A new finish of the same session is a new key.
    later = DateTime.add(@now, 120)

    row
    |> Ecto.Changeset.change(state: "idle", state_at: later, finished_at: later)
    |> Repo.update!()

    at(clock, 125)
    check(restarted)
    assert length(sent()) == 1
  end

  test "finishes older than two minutes when the board starts are not sent", %{clock: clock} do
    _old = done(coordinator(), DateTime.add(@now, -3600))
    start(clock)
    assert sent() == []
  end

  test "board.finish_notifications = false sends none", %{clock: clock} do
    row = done(coordinator())
    at(clock, 5)
    start(clock, enabled: false)
    assert sent() == []
    assert %{state: "skipped"} = Repo.get_by!(FinishNotificationRecord, session_id: row.id)
    assert FinishNotifications.browser(DateTime.add(@now, 5)) == []
  end

  test "board.os_notifications = false or another platform keeps only the browser channel",
       %{clock: clock} do
    done(coordinator())
    at(clock, 5)
    start(clock, os_enabled: false)
    assert sent() == []
    assert [_] = FinishNotifications.browser(DateTime.add(@now, 5))
    stop_supervised!(FinishNotifications)

    done(coordinator(name: "release"))
    start(clock, platform: {:unix, :linux})
    assert sent() == []
    assert length(FinishNotifications.browser(DateTime.add(@now, 5))) == 2
  end

  test "the config check accepts board.finish_notifications and the switch reads it" do
    assert :ok = Foreman.Config.Schema.validate(%{"board" => %{"finish_notifications" => false}})

    assert {:error, _} =
             Foreman.Config.Schema.validate(%{"board" => %{"finish_notifications" => "no"}})

    refute FinishNotifications.enabled?(%{
             config: %{"board" => %{"finish_notifications" => false}}
           })

    assert FinishNotifications.enabled?(%{config: %{"board" => %{}}})
    assert FinishNotifications.enabled?(nil)
  end

  test "the browser channel drops a finish once it is seen" do
    row = done(coordinator())

    pid =
      start_supervised!(
        {FinishNotifications,
         subscribe: false,
         interval: :infinity,
         enabled: true,
         platform: :none,
         now: fn -> DateTime.add(@now, 5) end}
      )

    _ = :sys.get_state(pid)
    assert [_] = FinishNotifications.browser(DateTime.add(@now, 5))
    {:ok, _} = AgentSessions.mark_seen(row.id, now: DateTime.add(@now, 30))
    assert FinishNotifications.browser(DateTime.add(@now, 30)) == []
  end

  test "deciding and sending takes no lock on and makes no write to the session row",
       %{clock: clock} do
    done(coordinator())
    done(coordinator(name: "release"), DateTime.add(@now, -3600))
    at(clock, 5)
    parent = self()
    ref = make_ref()

    :telemetry.attach(
      "finish-#{inspect(ref)}",
      [:foreman, :repo, :query],
      fn _, _, %{query: query}, _ -> send(parent, {ref, query}) end,
      nil
    )

    start(clock)
    :telemetry.detach("finish-#{inspect(ref)}")
    queries = collect(ref)
    assert Enum.any?(queries, &(&1 =~ ~r/^INSERT INTO "session_finish_notifications"/))
    refute Enum.any?(queries, &(&1 =~ ~r/^(UPDATE|INSERT INTO|DELETE FROM) "agent_sessions"/))
    refute Enum.any?(queries, &(&1 =~ ~r/FOR (UPDATE|SHARE|NO KEY UPDATE|KEY SHARE)/))
    refute Enum.any?(queries, &(&1 =~ ~r/pg_advisory/))
    assert length(sent()) == 1
  end

  defp collect(ref) do
    receive do
      {^ref, query} -> [query | collect(ref)]
    after
      0 -> []
    end
  end

  defp tick(history, title, mark, now) do
    runner = fn _, args, _ ->
      cond do
        "list-panes" in args ->
          {"%1\t@1\twork\tcoordinator\t1\t\t\t#{mark}\t1\t0\t0,0\t#{title}\tclaude\n", 0}

        "capture-pane" in args ->
          {File.read!("test/fixtures/session_status/idle_after_turn.txt"), 0}

        true ->
          {"", 0}
      end
    end

    Sessions.reconcile(history, runner: runner, now: now)
  end
end
