defmodule ForemanWeb.SessionPinsLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures

  setup do
    Application.put_env(:foreman, :session_tree_tmux, runner: fn _, _, _ -> {"", 0} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)
    :ok
  end

  test "pinned tree rows retain identity columns and show the build's coordinator", %{conn: conn} do
    parent = agent_session(name: "coordinator", kind: "main_coordinator")

    row =
      agent_session(
        name: "pins",
        parent_id: parent.id,
        ticket: "fm-2a4.1",
        branch: "feat/pins",
        harness: "pi",
        model: "gpt"
      )

    Foreman.AgentSessions.pin(parent.id)
    Foreman.AgentSessions.pin(row.id)
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#pinned-row-#{parent.id} .bb-session-kind", "main")
    assert has_element?(view, "#pinned-row-#{row.id} .bb-session-ticket", "fm-2a4.1 · feat/pins")
    assert has_element?(view, "#pinned-row-#{row.id} .bb-session-harness", "pi · gpt")
    assert has_element?(view, "#pinned-from-#{row.id}", "from coordinator")
  end

  test "pinned marks are persistent and filled in both groups and views", %{conn: conn} do
    row = agent_session()
    Foreman.AgentSessions.pin(row.id)
    {:ok, view, _} = live(conn, "/sessions")

    for id <- ["pin-#{row.id}", "pinned-pin-#{row.id}"] do
      assert has_element?(
               view,
               "##{id}.bb-session-pin-pinned[aria-label='Unpin'] .hero-bookmark-solid"
             )
    end

    view |> element("#sessions-view-grid") |> render_click()

    for id <- ["grid-pin-#{row.id}", "pinned-grid-pin-#{row.id}"] do
      assert has_element?(view, "##{id}.bb-session-pin-pinned .hero-bookmark-solid")
    end

    view |> element("#grid-pin-#{row.id}") |> render_click()
    assert has_element?(view, "#grid-pin-#{row.id}:not(.bb-session-pin-pinned) .hero-bookmark")
  end

  test "grid pins keep their normal badge and remain in the all-sessions grid", %{conn: conn} do
    row = agent_session()
    {:ok, view, _} = live(conn, "/sessions")
    view |> element("#sessions-view-grid") |> render_click()
    refute has_element?(view, "#pinned-group")
    assert has_element?(view, "#grid-pin-#{row.id}[aria-label='Pin'][title='Pin']")
    view |> element("#grid-pin-#{row.id}") |> render_click()
    assert has_element?(view, "#pinned-grid-card-#{row.id}")
    assert has_element?(view, "#grid-card-#{row.id}")
    assert has_element?(view, "#pinned-grid-state-#{row.id}", "Working")
    view |> element("#pinned-grid-pin-#{row.id}") |> render_click()
    refute has_element?(view, "#pinned-group")
  end

  test "ended pins stay above both views while Show ended controls the tree", %{conn: conn} do
    row = agent_session() |> Foreman.AgentSessions.end_session()
    Foreman.AgentSessions.pin(row.id)
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#pinned-state-#{row.id}", "Ended")
    refute has_element?(view, "#tree-row-#{row.id}")
    view |> element("#show-ended-form") |> render_change(%{"ended" => "true"})
    assert has_element?(view, "#tree-row-#{row.id}")
    view |> element("#show-ended-form") |> render_change(%{"ended" => "false"})
    view |> element("#sessions-view-grid") |> render_click()
    assert has_element?(view, "#pinned-grid-state-#{row.id}", "Ended")
    refute has_element?(view, "#grid-card-#{row.id}")
  end

  test "pin stays in the tree and survives reload; unpin hides the empty group", %{conn: conn} do
    row = agent_session()
    {:ok, view, _} = live(conn, "/sessions")
    refute has_element?(view, "#pinned-group")
    assert has_element?(view, "#pin-#{row.id}[aria-label='Pin'][title='Pin']")
    view |> element("#pin-#{row.id}") |> render_click()
    assert has_element?(view, "#pinned-group", "Pinned 1")
    assert has_element?(view, "#pinned-row-#{row.id}")
    assert has_element?(view, "#tree-row-#{row.id}")
    {:ok, reload, _} = live(conn, "/sessions")
    assert has_element?(reload, "#pinned-row-#{row.id}")
    reload |> element("#pinned-pin-#{row.id}[aria-label='Unpin']") |> render_click()
    refute has_element?(reload, "#pinned-group")
  end
end
