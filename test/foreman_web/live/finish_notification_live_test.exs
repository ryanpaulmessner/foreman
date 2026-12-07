defmodule ForemanWeb.FinishNotificationLiveTest do
  @moduledoc "The browser side of the session finish path (sessions-polish decision 8)."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, FinishNotifications}

  setup do
    finish = DateTime.add(DateTime.utc_now(), -10)

    row =
      agent_session(name: "sessions-attention", kind: "epic_coordinator", project: "foreman")
      |> Ecto.Changeset.change(state: "idle", state_at: finish, finished_at: finish)
      |> Foreman.Repo.update!()

    pid =
      start_supervised!(
        {FinishNotifications,
         subscribe: false, interval: :infinity, platform: :none, enabled: true}
      )

    _ = :sys.get_state(pid)
    %{row: row}
  end

  test "every page pushes the finish beside the card snapshot, and a reload gets the same id",
       %{conn: conn, row: row} do
    {:ok, view, _} = live(conn, "/needs-you")
    assert_push_event(view, "notification_snapshot", %{requests: []})
    assert_push_event(view, "finish_snapshot", %{finishes: [finish]})

    assert %{
             title: "sessions-attention finished",
             body: "foreman · epic coordinator",
             url: url
           } = finish

    assert url == "/sessions/#{row.id}"
    {:ok, session_page, _} = live(conn, url)
    assert render(session_page) =~ row.name

    {:ok, reloaded, _} = live(conn, "/sessions")
    assert_push_event(reloaded, "finish_snapshot", %{finishes: [^finish]})
    render_hook(reloaded, "finish_sync", %{})
    assert_reply(reloaded, %{finishes: [^finish]})
  end

  test "a seen finish leaves the browser snapshot", %{conn: conn, row: row} do
    {:ok, _} = AgentSessions.mark_seen(row.id)
    {:ok, view, _} = live(conn, "/sessions")
    assert_push_event(view, "finish_snapshot", %{finishes: []})
  end
end
