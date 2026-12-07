defmodule ForemanWeb.SessionSnoozeLiveTest do
  @moduledoc "Session snooze on the Sessions page, Tree and Grid (sessions-polish decision 6)."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, Repo, Snoozes}

  setup do
    Application.put_env(:foreman, :session_tree_tmux, runner: fn _, _, _ -> {"", 0} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)
    :ok
  end

  defp in_state(name, state, attrs \\ []) do
    row = agent_session(Keyword.merge([name: name], attrs))
    row |> Ecto.Changeset.change(state: state) |> Repo.update!()
  end

  defp done(name, attrs \\ []) do
    row = in_state(name, "idle", attrs)
    row |> Ecto.Changeset.change(finished_at: row.state_at) |> Repo.update!()
  end

  defp open(conn, mode) do
    {:ok, view, _} = live(conn, "/sessions")
    if mode == :grid, do: view |> element("#sessions-view-grid") |> render_click()
    view
  end

  defp prefix(:grid), do: "grid-"
  defp prefix(:tree), do: ""

  defp card(mode, id), do: if(mode == :grid, do: "#grid-card-#{id}", else: "#tree-row-#{id}")

  defp refresh(view), do: send(view.pid, {:notification, :foreman_events, %{}})

  for mode <- [:tree, :grid] do
    test "#{mode}: Working, Done and Idle rows have Snooze; a waiting row has none", %{conn: conn} do
      working = in_state("working", "working")
      finished = done("finished")
      idle = in_state("resting", "idle")
      waiting = in_state("asking", "working")
      AgentSessions.fire(waiting, :asked)
      view = open(conn, unquote(mode))
      p = prefix(unquote(mode))

      for row <- [working, finished, idle] do
        assert has_element?(view, "##{p}snooze-session-#{row.id}")
        assert has_element?(view, "##{p}snooze-session-#{row.id}", "Snooze #{row.name}")
        assert has_element?(view, "##{p}snooze-session-#{row.id} [title='Snooze']")
        assert has_element?(view, "##{p}snooze-hour-#{row.id}", "1 hour")
        assert has_element?(view, "##{p}snooze-tomorrow-#{row.id}", "Tomorrow")
      end

      refute has_element?(view, "##{p}snooze-session-#{waiting.id}")
      refute has_element?(view, "#snoozed-sessions")
    end

    test "#{mode}: snoozing hides the row and its Done count; the group shows it with Wake", %{
      conn: conn
    } do
      working = in_state("working", "working")
      finished = done("finished")
      idle = in_state("resting", "idle")
      AgentSessions.pin(finished.id)
      view = open(conn, unquote(mode))
      p = prefix(unquote(mode))
      assert has_element?(view, "#done-strip h2", "Done 1")

      for row <- [working, finished, idle] do
        view |> element("##{p}snooze-hour-#{row.id}") |> render_click()
        refute has_element?(view, card(unquote(mode), row.id))
        assert has_element?(view, "#snoozed-row-#{row.id}", row.name)
        assert has_element?(view, "#snoozed-until-#{row.id}", "until")
        assert has_element?(view, "#wake-session-#{row.id}", "Wake")
      end

      assert has_element?(view, "#snoozed-sessions:not([open]) summary", "Snoozed 3")
      refute has_element?(view, "#done-strip")
      refute has_element?(view, "#pinned-group")

      view |> element("#wake-session-#{finished.id}") |> render_click()
      assert has_element?(view, card(unquote(mode), finished.id))
      assert has_element?(view, "##{unquote(mode)}-state-#{finished.id}-label", "Done")
      assert has_element?(view, "#done-strip h2", "Done 1")
      assert has_element?(view, "#pinned-group")
      assert has_element?(view, "#snoozed-sessions summary", "Snoozed 2")
    end

    test "#{mode}: the time wakes a session, and one that finished meanwhile is Done", %{
      conn: conn
    } do
      row = in_state("finisher", "working")
      view = open(conn, unquote(mode))
      view |> element("##{prefix(unquote(mode))}snooze-hour-#{row.id}") |> render_click()
      finish = DateTime.utc_now()

      AgentSessions.get(row.id)
      |> Ecto.Changeset.change(state: "idle", state_at: finish, finished_at: finish)
      |> Repo.update!()

      refresh(view)
      refute has_element?(view, card(unquote(mode), row.id))
      refute has_element?(view, "#done-strip")
      Snoozes.reconcile(now: DateTime.add(DateTime.utc_now(), 3601))
      refresh(view)
      assert has_element?(view, "##{unquote(mode)}-state-#{row.id}-label", "Done")
      assert has_element?(view, "#done-strip h2", "Done 1")
      refute has_element?(view, "#snoozed-sessions")
    end

    test "#{mode}: a snoozed session that asks Ryan is back at once, waiting", %{conn: conn} do
      row = in_state("asker", "working")
      view = open(conn, unquote(mode))
      view |> element("##{prefix(unquote(mode))}snooze-hour-#{row.id}") |> render_click()
      refute has_element?(view, card(unquote(mode), row.id))
      AgentSessions.fire(row.id, :asked)
      refresh(view)
      assert has_element?(view, "##{unquote(mode)}-state-#{row.id}-label", "Waiting on you")
      assert has_element?(view, "#waiting-#{row.id}")
      refute has_element?(view, "#snoozed-sessions")
    end

    test "#{mode}: a failed snooze shows the error line and keeps the row", %{conn: conn} do
      row = in_state("racing", "working")
      view = open(conn, unquote(mode))
      assert has_element?(view, "##{prefix(unquote(mode))}snooze-hour-#{row.id}")
      # The session starts to wait after the page drew its menu; the menu click still comes.
      AgentSessions.fire(row.id, :asked)
      render_click(view, "snooze-session", %{"id" => row.id, "preset" => "hour"})
      assert has_element?(view, "#sessions-result", "Not snoozed. Try again.")
      assert has_element?(view, card(unquote(mode), row.id))
      assert Snoozes.open("session", row.id) == nil
    end
  end

  for mode <- [:tree, :grid] do
    test "#{mode}: a snoozed coordinator with live builds stays as their parent (Ryan's decision)",
         %{conn: conn} do
      parent = in_state("lead", "idle", kind: "epic_coordinator", harness: "claude")

      parent
      |> Ecto.Changeset.change(finished_at: parent.state_at)
      |> Repo.update!()

      build = in_state("child", "working", parent_id: parent.id)
      lone = in_state("lone", "idle", kind: "epic_coordinator", harness: "claude")
      view = open(conn, unquote(mode))
      p = prefix(unquote(mode))
      view |> element("##{p}snooze-hour-#{parent.id}") |> render_click()
      view |> element("##{p}snooze-hour-#{lone.id}") |> render_click()
      assert has_element?(view, card(unquote(mode), parent.id))
      assert has_element?(view, "##{unquote(mode)}-state-#{parent.id}-label", "Idle")
      assert has_element?(view, card(unquote(mode), build.id))
      refute has_element?(view, card(unquote(mode), lone.id))
      refute has_element?(view, "#done-strip")
      assert has_element?(view, "#snoozed-row-#{parent.id}")
      assert has_element?(view, "#snoozed-row-#{lone.id}")
    end
  end

  test "a reload keeps the snooze and the group stays folded", %{conn: conn} do
    row = in_state("kept", "idle")
    {:ok, _} = Snoozes.put("session", row.id, DateTime.add(DateTime.utc_now(), 3600))
    view = open(conn, :tree)
    refute has_element?(view, "#tree-row-#{row.id}")
    assert has_element?(view, "#snoozed-sessions:not([open])")
    assert has_element?(view, "#snoozed-row-#{row.id}[data-key-row='/sessions/#{row.id}']")
  end

  test "an unknown preset is a failed snooze", %{conn: conn} do
    row = in_state("odd", "idle")
    view = open(conn, :tree)
    render_click(view, "snooze-session", %{"id" => row.id, "preset" => "never"})
    assert has_element?(view, "#sessions-result", "Not snoozed. Try again.")
  end
end
