defmodule ForemanWeb.SessionSeenLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.AgentSessions

  setup do
    parent = self()
    handler = "seen-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "UPDATE \"agent_sessions\" SET \"seen_at\""),
          do: send(parent, :seen_write)
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)
    :ok
  end

  test "focused visible output sets seen after two seconds, not before", %{conn: conn} do
    row = agent_session(name: "seen-output", pane_id: "%8")
    {:ok, view, _} = live(conn, "/sessions/#{row.id}?tab=output")

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: true})

    refute_receive :seen_write, 1_800
    assert AgentSessions.get(row.id).seen_at == nil
    assert_receive :seen_write, 1_000
    assert %DateTime{} = AgentSessions.get(row.id).seen_at
    GenServer.stop(view.pid)
  end

  for {label, signal} <- [
        {"background", %{visible: false, focused: true}},
        {"blurred", %{visible: true, focused: false}}
      ] do
    test "#{label} output does not set seen", %{conn: conn} do
      row = agent_session(name: "unseen-output", pane_id: "%8")
      {:ok, view, _} = live(conn, "/sessions/#{row.id}?tab=output")

      view
      |> element("#session-output")
      |> render_hook("output-visibility", unquote(Macro.escape(signal)))

      refute_receive :seen_write, 2_100
      assert AgentSessions.get(row.id).seen_at == nil
      GenServer.stop(view.pid)
    end
  end

  test "leaving the output tab cancels the dwell", %{conn: conn} do
    row = agent_session(name: "other-tab", pane_id: "%8")
    {:ok, view, _} = live(conn, "/sessions/#{row.id}?tab=output")

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: true})

    view |> element("#session-tab-details") |> render_click()
    assert has_element?(view, "#session-details")
    refute_receive :seen_write, 2_100
    assert AgentSessions.get(row.id).seen_at == nil
    GenServer.stop(view.pid)
  end

  test "patching to another session starts a new two-second dwell", %{conn: conn} do
    first = agent_session(name: "first-look", pane_id: "%8")
    second = agent_session(name: "second-look", pane_id: "%9")
    {:ok, view, _} = live(conn, "/sessions/#{first.id}?tab=output")

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: true})

    refute_receive :seen_write, 1_100
    render_patch(view, "/sessions/#{second.id}?tab=output")
    refute_receive :seen_write, 1_500
    assert AgentSessions.get(first.id).seen_at == nil
    assert AgentSessions.get(second.id).seen_at == nil
    assert_receive :seen_write, 1_000
    GenServer.stop(view.pid)
  end

  test "losing focus cancels the dwell", %{conn: conn} do
    row = agent_session(name: "lost-focus", pane_id: "%8")
    {:ok, view, _} = live(conn, "/sessions/#{row.id}?tab=output")

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: true})

    view
    |> element("#session-output")
    |> render_hook("output-visibility", %{visible: true, focused: false})

    refute_receive :seen_write, 2_100
    assert AgentSessions.get(row.id).seen_at == nil
    GenServer.stop(view.pid)
  end
end
