defmodule ForemanWeb.SnoozedDoneTargetsTest do
  @moduledoc "A snoozed Done session is not an `n` key target and not in the picker's Done group."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, Snoozes}

  setup do
    original = Application.fetch_env!(:foreman, :pane_capture_runner)
    Application.put_env(:foreman, :pane_capture_runner, fn "tmux", _, _ -> {"screen", 0} end)
    on_exit(fn -> Application.put_env(:foreman, :pane_capture_runner, original) end)
    :ok
  end

  defp done(name) do
    row = agent_session(name: name)
    {:ok, row, _} = AgentSessions.fire(row, :output_changed)
    {:ok, row, _} = AgentSessions.fire(row, :quiet)
    {:ok, row} = AgentSessions.mark_not_seen(row.id)
    row
  end

  test "a snoozed Done session is skipped by n and left out of the picker's Done group", %{
    conn: conn
  } do
    snoozed = done("snoozed-done")
    shown = done("shown-done")
    {:ok, _} = Snoozes.put("session", snoozed.id, DateTime.add(DateTime.utc_now(), 3600))

    refute Enum.any?(ForemanWeb.SessionsLive.page_order(), &(elem(&1, 0) == snoozed.id))
    assert {shown.id, true} in ForemanWeb.SessionsLive.page_order()

    {:ok, view, _} = live(conn, "/answers")
    render_hook(view, "board-key", %{action: "next"})
    assert_redirect(view, "/sessions?peek=#{shown.id}")

    {:ok, sessions, _} = live(conn, "/sessions")
    render_hook(sessions, "board-key", %{action: "next"})
    assert_patch(sessions, "/sessions?peek=#{shown.id}")

    {:ok, page, _} = live(conn, "/answers")
    render_hook(page, "panels", %{event: "picker"})
    picker = find_live_child(page, "picker")
    assert has_element?(picker, "#picker-group-done #picker-session-#{shown.id}")
    refute has_element?(picker, "#picker-group-done #picker-session-#{snoozed.id}")
  end
end
