defmodule ForemanWeb.PeekLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures

  setup do
    original = Application.fetch_env!(:foreman, :pane_capture_runner)
    parent = self()

    Application.put_env(:foreman, :pane_capture_runner, fn "tmux", args, _ ->
      send(parent, {:capture, List.last(args)})
      {"live screen", 0}
    end)

    on_exit(fn -> Application.put_env(:foreman, :pane_capture_runner, original) end)
    :ok
  end

  test "a live peek reads only while visible and retains the last screen on close", %{conn: conn} do
    row = agent_session(pane_id: "%41")
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-output-loading", "Reading the terminal…")
    refute_receive {:capture, _}, 100
    render_hook(view, "peek-visibility", %{visible: true})
    assert_receive {:capture, "%41"}, 2_000
    render_async(view)
    assert has_element?(view, "#peek-output-body", "live screen")
    render_hook(view, "peek-visibility", %{visible: false})
    refute_receive {:capture, _}, 2_100
    assert %{output: "live screen"} = Foreman.SessionCaptures.get(row.id)
    render_hook(view, "peek-visibility", %{visible: true})
    assert_receive {:capture, "%41"}, 2_000
    render_async(view)
    ref = Process.monitor(view.pid)
    GenServer.stop(view.pid, :normal)
    assert_receive {:DOWN, ^ref, :process, _, :normal}
    refute_receive {:capture, _}, 2_100
  end

  test "only two seconds in a focused visible peek clears Done", %{conn: conn} do
    row = done_session()
    watch_seen_updates()
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    render_hook(view, "peek-visibility", %{visible: true, focused: false})
    refute_receive :seen_write, 2_100
    render_hook(view, "peek-visibility", %{visible: false, focused: true})
    refute_receive :seen_write, 2_100
    started = System.monotonic_time(:millisecond)
    render_hook(view, "peek-visibility", %{visible: true, focused: true})
    assert_receive :seen_write, 2_500
    assert System.monotonic_time(:millisecond) - started >= 2_000
    assert Foreman.AgentSessions.get(row.id).seen_at != nil
  end

  test "blurring or closing a peek before its dwell leaves Done unread", %{conn: conn} do
    row = done_session()
    watch_seen_updates()
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    render_hook(view, "peek-visibility", %{visible: true, focused: true})
    refute_receive :seen_write, 1_000
    render_hook(view, "peek-visibility", %{visible: true, focused: false})
    refute_receive :seen_write, 2_100
    assert Foreman.AgentSessions.get(row.id).seen_at == nil
    render_hook(view, "peek-visibility", %{visible: true, focused: true})
    ref = Process.monitor(view.pid)
    GenServer.stop(view.pid, :normal)
    assert_receive {:DOWN, ^ref, :process, _, :normal}
    refute_receive :seen_write, 2_100
    assert Foreman.AgentSessions.get(row.id).seen_at == nil
  end

  defp done_session do
    row = agent_session()
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :quiet)
    {:ok, row} = Foreman.AgentSessions.mark_not_seen(row.id)
    row
  end

  defp watch_seen_updates do
    parent = self()
    handler = "peek-seen-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "UPDATE \"agent_sessions\"") and
             String.contains?(meta.query, "\"seen_at\"") do
          send(parent, :seen_write)
        end
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)
  end

  test "the peek header ends a working session's status with its evidence", %{conn: conn} do
    row = agent_session(pane_id: "%41", kind: "epic_coordinator")
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)

    row
    |> Ecto.Changeset.change(
      status_signal: "rule",
      status_rule: "working",
      state_at: DateTime.add(DateTime.utc_now(), -120)
    )
    |> Foreman.Repo.update!()

    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-state-label", "Working")
    assert has_element?(view, "#peek-state-second", "for 2 min · screen")
  end

  test "an ended session's peek header has no evidence part", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    row = row |> Ecto.Changeset.change(status_signal: "screen") |> Foreman.Repo.update!()
    row = Foreman.AgentSessions.end_session(row)
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-state-label", "Ended")
    refute has_element?(view, "#peek-state", "screen")
    refute has_element?(view, "#peek-state", "activity rule")
  end

  test "the compact header has named controls and build context", %{conn: conn} do
    parent = agent_session(name: "coordinator", kind: "main_coordinator")
    row = agent_session(name: "build", parent_id: parent.id)
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-heading", "build")
    assert has_element?(view, "#peek-context", "from coordinator")
    assert has_element?(view, "#peek-close[aria-label='Close peek'][title='Close peek']")
    assert has_element?(view, "#peek-open-page[href='/sessions/#{row.id}']")
  end

  test "a rule-made waiting card offers its source session's peek", %{conn: conn} do
    row = agent_session(pane_id: "%41", state: "waiting.permission")

    card =
      Foreman.Repo.insert!(%Foreman.Requests.Request{
        repo_key: "sample",
        bead_id: "s-1",
        kind: "session_waiting",
        actor: "system",
        state: "pending",
        agent_session_id: row.id,
        facts: %{
          "source" => "rule",
          "question" => "Permission needed",
          "state" => "waiting.permission"
        }
      })

    {:ok, view, _} = live(conn, "/needs-you?card=#{card.id}")
    assert has_element?(view, "#card-source-#{card.id}-link[data-peek-id='#{row.id}']")
    render_hook(view, "panels", %{event: "peek", id: row.id})
    child = find_live_child(view, "peek-session-#{row.id}")
    assert has_element?(child, "#peek-heading", row.name)
  end

  test "a saved screen is rendered with its capture time", %{conn: conn} do
    row = agent_session(state: "ended", ended_at: DateTime.utc_now())
    {:ok, _} = Foreman.SessionCaptures.save(row.id, "saved screen", :poll, DateTime.utc_now())
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-output-body", "saved screen")
    assert has_element?(view, "#peek-output-head", "Saved")
  end

  test "a stop capture keeps the reason shown on the session page", %{conn: conn} do
    row = agent_session(name: "stopped", ended_at: DateTime.utc_now())
    {:ok, _} = Foreman.SessionCaptures.save(row.id, "stopped screen", :stop, DateTime.utc_now())
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-output-head", "when you pressed Stop")
  end

  test "Focus terminal reports a pane that is no longer available", %{conn: conn} do
    row = agent_session(pane_id: "%41")
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    view |> element("#peek-focus") |> render_click()

    assert has_element?(
             view,
             "#peek-focus-result",
             "Could not focus the terminal. Open the session for details."
           )
  end

  test "a stale id has only the not-found header and Close", %{conn: conn} do
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => "stale"})
    assert has_element?(view, "#peek-heading", "This session is not on the board.")
    assert has_element?(view, "#peek-close")
    refute has_element?(view, "#peek-output")
  end

  test "tmux errors retain old output and disable Focus terminal", %{conn: conn} do
    row = agent_session(pane_id: "%41")
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    render_hook(view, "peek-visibility", %{visible: true})
    render_async(view)
    Application.put_env(:foreman, :pane_capture_runner, fn _, _, _ -> {"down", 1} end)
    send(view.pid, :pane_tick)
    render(view)
    render_async(view)

    assert has_element?(
             view,
             "#peek-output-error",
             "Cannot read the terminal: tmux does not answer."
           )

    assert has_element?(view, "#peek-output-error", "Old output")
    assert has_element?(view, "#peek-output-body", "live screen")
    assert has_element?(view, "#peek-focus[disabled]")
  end

  test "Sessions and Needs you reload a peek and a Back patch closes it", %{conn: conn} do
    row = agent_session(state: "ended", ended_at: DateTime.utc_now())

    for path <- ["/sessions", "/needs-you"] do
      {:ok, view, _} = live(conn, path <> "?peek=" <> row.id)
      assert has_element?(view, "#peek-panel")
      child = find_live_child(view, "peek-session-#{row.id}")
      assert has_element?(child, "#peek-heading", row.name)
      render_patch(view, path)
      refute has_element?(view, "#peek-panel")
    end
  end

  test "a Done strip card offers Peek without leaving Sessions", %{conn: conn} do
    row = done_session()
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#done-peek-#{row.id}[aria-label='Peek at #{row.name}']")
    render_hook(view, "panels", %{event: "peek", id: row.id})
    child = find_live_child(view, "peek-session-#{row.id}")
    assert has_element?(child, "#peek-state", "Done")
    assert has_element?(view, "#sessions-page")
  end

  test "pinned sessions offer distinct Peek controls in tree and grid", %{conn: conn} do
    row = agent_session(name: "pinned")
    Foreman.AgentSessions.pin(row.id)
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#pinned-peek-#{row.id}")
    assert has_element?(view, "#pinned-pin-#{row.id}")
    assert has_element?(view, "#peek-#{row.id}")
    render_click(view, "sessions-view", %{view: "grid"})
    assert has_element?(view, "#pinned-grid-peek-#{row.id}")
    assert has_element?(view, "#pinned-grid-pin-#{row.id}")
    assert has_element?(view, "#grid-peek-#{row.id}")
  end

  test "tree and grid offer Peek, including ended sessions", %{conn: conn} do
    live_row = agent_session(name: "live", pane_id: "%41")
    dead = agent_session(name: "dead", state: "ended", ended_at: DateTime.utc_now())
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#peek-#{live_row.id}")
    render_click(view, "toggle-ended")
    assert has_element?(view, "#peek-#{dead.id}")
    render_click(view, "sessions-view", %{view: "grid"})
    assert has_element?(view, "#grid-peek-#{live_row.id}")
    assert has_element?(view, "#grid-peek-#{dead.id}")
  end

  test "a second peek replaces the reader; its own page refuses a duplicate reader", %{conn: conn} do
    one = agent_session(name: "one", pane_id: "%41")
    two = agent_session(name: "two", pane_id: "%42")
    {:ok, view, _} = live(conn, "/sessions/#{one.id}?tab=timeline")
    refute has_element?(view, "[aria-label='Peek at one']")
    render_hook(view, "panels", %{event: "peek", id: one.id})
    refute has_element?(view, "#peek-panel")
    render_hook(view, "panels", %{event: "peek", id: two.id})
    child = find_live_child(view, "peek-session-#{two.id}")
    render_hook(child, "peek-visibility", %{visible: true})
    assert_receive {:capture, "%42"}, 2_000
    refute_receive {:capture, "%41"}, 100
    render_hook(view, "panels", %{event: "close"})
    refute has_element?(view, "#peek-panel")
  end

  test "switching a peek stops the old reader before reading the next pane", %{conn: conn} do
    one = agent_session(name: "one", pane_id: "%41")
    two = agent_session(name: "two", pane_id: "%42")
    {:ok, view, _} = live(conn, "/sessions?peek=#{one.id}")
    first = find_live_child(view, "peek-session-#{one.id}")
    render_hook(first, "peek-visibility", %{visible: true})
    assert_receive {:capture, "%41"}, 2_000
    render_async(first)
    ref = Process.monitor(first.pid)
    render_hook(view, "panels", %{event: "peek", id: two.id})
    assert_receive {:DOWN, ^ref, :process, _, _}, 2_000
    second = find_live_child(view, "peek-session-#{two.id}")
    render_hook(second, "peek-visibility", %{visible: true})
    assert_receive {:capture, "%42"}, 2_000
    refute_receive {:capture, "%41"}, 2_100
    render_hook(view, "panels", %{event: "close"})
    refute has_element?(view, "#peek-panel")
  end

  test "replacing a peek during capture cannot save old output to the new session", %{conn: conn} do
    parent = self()

    Application.put_env(:foreman, :pane_capture_runner, fn _, args, _ ->
      if List.last(args) == "%41" do
        send(parent, {:blocked_capture, self()})

        receive do
          :finish -> {"old target output", 0}
        end
      else
        {"new target output", 0}
      end
    end)

    one = agent_session(name: "one", pane_id: "%41")
    two = agent_session(name: "two", pane_id: "%42")
    {:ok, view, _} = live(conn, "/sessions?peek=#{one.id}")
    first = find_live_child(view, "peek-session-#{one.id}")
    render_hook(first, "peek-visibility", %{visible: true})
    assert_receive {:blocked_capture, capture}, 2_000
    render_hook(view, "panels", %{event: "peek", id: two.id})
    send(capture, :finish)
    second = find_live_child(view, "peek-session-#{two.id}")
    render_hook(second, "peek-visibility", %{visible: true})
    render_async(second)
    assert has_element?(second, "#peek-output-body", "new target output")
    render_hook(second, "peek-visibility", %{visible: false})
    assert %{output: "new target output"} = Foreman.SessionCaptures.get(two.id)
    assert Foreman.SessionCaptures.get(one.id) == nil
  end

  test "the card text and card address survive a peek", %{conn: conn} do
    row = agent_session(pane_id: "%41")

    card =
      Foreman.Repo.insert!(%Foreman.Requests.Request{
        repo_key: "sample",
        bead_id: "s-1",
        kind: "decision",
        actor: "pi",
        state: "pending",
        agent_session_id: row.id,
        facts: %{"question" => "Which?", "options" => ["Keep"]}
      })

    {:ok, view, _} = live(conn, "/needs-you?card=#{card.id}")
    assert has_element?(view, "#card-source-#{card.id}-link[data-peek-id='#{row.id}']")

    render_change(view, "resolve-text", %{
      "card_id" => card.id,
      "decision" => %{"note" => "Keep this draft"}
    })

    render_hook(view, "panels", %{event: "peek", id: row.id})
    assert_patch(view, "/needs-you?card=#{card.id}&peek=#{row.id}")
    assert has_element?(view, "#peek-panel")
    render_hook(view, "panels", %{event: "close"})
    assert_patch(view, "/needs-you?card=#{card.id}")
    send(view.pid, :reconcile)
    assert has_element?(view, "#decision-#{card.id} textarea", "Keep this draft")
  end

  test "an ended session with no saved screen explains the empty output", %{conn: conn} do
    row = agent_session(state: "ended", ended_at: DateTime.utc_now())
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PeekLive, session: %{"id" => row.id})
    assert has_element?(view, "#peek-output-empty", "No output was saved for this session.")
    assert has_element?(view, "#peek-focus[disabled]")
    assert has_element?(view, "#peek-ended", "The pane closed.")
  end
end
