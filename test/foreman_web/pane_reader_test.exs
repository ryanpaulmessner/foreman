defmodule ForemanWeb.PaneReaderTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures

  setup do
    original = Application.fetch_env!(:foreman, :pane_capture_runner)
    parent = self()

    Application.put_env(:foreman, :pane_capture_runner, fn "tmux", args, _ ->
      pane = List.last(args)
      at = System.monotonic_time(:millisecond)
      send(parent, {:capture, pane, at})
      {"#{pane} screen #{at}", 0}
    end)

    on_exit(fn -> Application.put_env(:foreman, :pane_capture_runner, original) end)
    :ok
  end

  test "another LiveView reads once per second while shown and visible", %{conn: conn} do
    row = agent_session(pane_id: "%41")
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PaneReaderLive, session: %{"id" => row.id})
    assert_receive {:capture, "%41", first}, 2_000
    render_async(view)
    assert has_element?(view, "#reader-screen", "%41 screen #{first}")
    assert_receive {:capture, "%41", second}, 2_000
    assert second - first >= 1_000
    render_async(view)
    assert has_element?(view, "#reader-screen", "%41 screen #{second}")
    render_hook(view, "view", %{shown: false, visible: true})
    refute_receive {:capture, "%41", _}, 2_100
    assert %{output: saved, reason: "poll"} = Foreman.SessionCaptures.get(row.id)
    assert saved == "%41 screen #{first}"

    render_hook(view, "view", %{shown: true, visible: true})
    assert_receive {:capture, "%41", _}, 2_000
    render_async(view)
    render_hook(view, "view", %{shown: true, visible: false})
    refute_receive {:capture, "%41", _}, 2_100
  end

  test "a capture that finishes after hiding does not publish or save output", %{conn: conn} do
    parent = self()

    Application.put_env(:foreman, :pane_capture_runner, fn "tmux", _, _ ->
      send(parent, {:capturing, self()})

      receive do
        :finish -> {"late screen", 0}
      end
    end)

    row = agent_session(pane_id: "%43")
    {:ok, view, _} = live_isolated(conn, ForemanWeb.PaneReaderLive, session: %{"id" => row.id})
    assert_receive {:capturing, capture}, 2_000
    render_hook(view, "view", %{shown: false, visible: true})
    send(capture, :finish)
    render_async(view)
    refute has_element?(view, "#reader-screen", "late screen")
    assert Foreman.SessionCaptures.get(row.id) == nil
    refute_receive {:capturing, _}, 2_100
  end

  test "two LiveViews read independent panes and closing respects the shared save limit", %{
    conn: conn
  } do
    one = agent_session(name: "one", pane_id: "%41")
    two = agent_session(name: "two", pane_id: "%42")
    {:ok, first, _} = live_isolated(conn, ForemanWeb.PaneReaderLive, session: %{"id" => one.id})
    {:ok, second, _} = live_isolated(conn, ForemanWeb.PaneReaderLive, session: %{"id" => two.id})
    assert_receive {:capture, "%41", _}, 2_000
    assert_receive {:capture, "%42", initial}, 2_000
    render_async(first)
    render_async(second)
    render_hook(first, "view", %{shown: false, visible: true})
    assert_receive {:capture, "%42", last}, 2_000
    render_async(second)
    assert has_element?(second, "#reader-screen", "%42 screen #{last}")
    refute_receive {:capture, "%41", _}, 100
    ref = Process.monitor(second.pid)
    GenServer.stop(second.pid, :normal)
    assert_receive {:DOWN, ^ref, :process, _, :normal}
    assert %{output: saved, reason: "poll"} = Foreman.SessionCaptures.get(two.id)
    assert saved == "%42 screen #{initial}"
    refute_receive {:capture, _, _}, 2_100
  end
end
