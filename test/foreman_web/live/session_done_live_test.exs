defmodule ForemanWeb.SessionDoneLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, Repo}

  setup do
    Application.put_env(:foreman, :session_tree_tmux, runner: fn _, _, _ -> {"", 0} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)
    :ok
  end

  defp idle(name, attrs \\ [], done \\ true) do
    row = agent_session(Keyword.merge([name: name], attrs))

    row
    |> Ecto.Changeset.change(state: "idle", finished_at: if(done, do: row.state_at))
    |> Repo.update!()
  end

  test "a Done session page shows the shared badge until its focused output dwell clears it", %{
    conn: conn
  } do
    row = idle("detail-result", pane_id: "%8")
    {:ok, view, _} = live(conn, "/sessions/#{row.id}?tab=details")
    assert has_element?(view, "#session-state-label", "Done")
    assert has_element?(view, "#session-done", "Done")
    view |> element("#session-tab-output") |> render_click()

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: true})

    ref = Process.monitor(view.pid)
    deadline = System.monotonic_time(:millisecond) + 3000
    await_seen(row.id, deadline)
    send(view.pid, {:notification, :foreman_events, %{}})
    assert has_element?(view, "#session-state-label", "Idle")
    GenServer.stop(view.pid)
    assert_receive {:DOWN, ^ref, :process, _, _}
  end

  defp await_seen(id, deadline) do
    if AgentSessions.get(id).seen_at == nil do
      assert System.monotonic_time(:millisecond) < deadline

      receive do
      after
        25 -> await_seen(id, deadline)
      end
    end
  end

  for mode <- [:tree, :grid] do
    test "#{mode} counts the visible label and keeps old idle sessions unmarked", %{conn: conn} do
      Foreman.Beads.Projection.replace(
        "done-test",
        Jason.encode!(%{id: "d-1", title: "Report", issue_type: "task", status: "open"})
      )

      Foreman.Overlay.apply_event({"done-test", "d-1"}, {:dispatch, %{window: "report"}})

      Foreman.Overlay.apply_event(
        {"done-test", "d-1"},
        {:report, %{path: "/private/tmp/done-mark/report"}}
      )

      review = idle("report", project: "done-test", ticket: "d-1")
      done = idle("done")
      old = idle("old", [], false)
      waiting = idle("waiting")
      AgentSessions.fire(waiting, :asked)
      {:ok, view, _} = live(conn, "/sessions")
      if unquote(mode) == :grid, do: view |> element("#sessions-view-grid") |> render_click()
      assert has_element?(view, "##{unquote(mode)}-state-#{review.id}-label", "In review")
      assert has_element?(view, "##{unquote(mode)}-state-#{old.id}-label", "Idle")
      assert has_element?(view, "#done-strip h2", "Done 1")
      assert has_element?(view, "#done-sessions.bb-session-waiting > #done-#{done.id}")
      refute has_element?(view, "#done-#{review.id}")
      assert has_element?(view, "#waiting-strip h2", "Waiting on you 1")

      if unquote(mode) == :grid do
        ids =
          view
          |> render()
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("#session-grid .bb-grid-card")
          |> LazyHTML.attribute("id")

        assert Enum.find_index(ids, &(&1 == "grid-card-#{waiting.id}")) <
                 Enum.find_index(ids, &(&1 == "grid-card-#{done.id}"))

        assert Enum.find_index(ids, &(&1 == "grid-card-#{done.id}")) <
                 Enum.find_index(ids, &(&1 == "grid-card-#{old.id}"))
      end
    end
  end

  for mode <- [:tree, :grid] do
    test "#{mode} folded counts and new waiting override remembered collapse", %{conn: conn} do
      parent = agent_session(name: "coordinator", kind: "main_coordinator")
      idle("one", parent_id: parent.id)
      idle("two", parent_id: parent.id)
      waiting = agent_session(name: "waiting", parent_id: parent.id)
      AgentSessions.fire(waiting, :asked)
      later = agent_session(name: "later", parent_id: parent.id)
      {:ok, view, _} = live(conn, "/sessions")
      if unquote(mode) == :grid, do: view |> element("#sessions-view-grid") |> render_click()
      render_hook(view, "restore-collapse", %{ids: [parent.id]})
      prefix = if unquote(mode) == :grid, do: "grid-", else: ""
      assert has_element?(view, "##{prefix}build-counts-#{parent.id}", "1 waiting · 2 done")
      assert has_element?(view, "##{prefix}collapse-#{parent.id}[aria-expanded='false']")
      AgentSessions.fire(later, :asked)
      send(view.pid, {:notification, :foreman_events, %{}})
      assert has_element?(view, "##{prefix}collapse-#{parent.id}[aria-expanded='true']")
      parent_id = parent.id
      assert_push_event(view, "save-collapse", %{id: ^parent_id, collapsed: false})
      render_hook(view, "restore-collapse", %{ids: [parent.id]})
      assert has_element?(view, "##{prefix}collapse-#{parent.id}[aria-expanded='true']")
    end
  end

  test "strip cards carry the full name and a human finish time on hover", %{conn: conn} do
    long = String.duplicate("long-session-name-", 4) <> "end"
    finished = ~U[2026-12-07 15:04:05.123456Z]

    done =
      idle(long)
      |> Ecto.Changeset.change(finished_at: finished)
      |> Repo.update!()

    waiting = agent_session(name: long <> "-waiting")
    AgentSessions.fire(waiting, :asked)
    {:ok, view, _} = live(conn, "/sessions")

    assert has_element?(view, "#done-name-#{done.id}[title='#{long}']", long)

    assert has_element?(
             view,
             "#done-time-#{done.id}[title='Monday, December 7, 2026 at 09:04 CST']"
           )

    refute view |> element("#done-time-#{done.id}") |> render() =~ "2026-12-07T"
    assert has_element?(view, "#waiting-name-#{waiting.id}[title='#{long}-waiting']", long)
  end

  for mode <- [:tree, :grid] do
    test "#{mode} shows Done, counts it, and both row actions update the mark", %{conn: conn} do
      row = idle("new-result")
      AgentSessions.pin(row.id)
      {:ok, view, _} = live(conn, "/sessions")
      if unquote(mode) == :grid, do: view |> element("#sessions-view-grid") |> render_click()
      prefix = if unquote(mode) == :grid, do: "grid-", else: ""
      assert has_element?(view, "##{unquote(mode)}-state-#{row.id}-label", "Done")
      assert has_element?(view, "#done-strip h2", "Done 1")
      assert has_element?(view, "#pinned-#{prefix}seen-#{row.id}")

      view
      |> element("##{prefix}seen-#{row.id}[aria-label='Mark as seen'][title='Mark as seen']")
      |> render_click()

      refute has_element?(view, "#done-strip")
      assert has_element?(view, "##{unquote(mode)}-state-#{row.id}-label", "Idle")
      view |> element("##{prefix}seen-#{row.id}[aria-label='Mark as not seen']") |> render_click()
      assert has_element?(view, "#done-strip h2", "Done 1")
    end
  end
end
