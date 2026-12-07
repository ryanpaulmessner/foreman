defmodule ForemanWeb.NextKeyLiveTest do
  @moduledoc "The `n` key with Done sessions (fm-df9.5)."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.AgentSessions

  setup do
    original = Application.fetch_env!(:foreman, :pane_capture_runner)
    Application.put_env(:foreman, :pane_capture_runner, fn "tmux", _, _ -> {"screen", 0} end)
    on_exit(fn -> Application.put_env(:foreman, :pane_capture_runner, original) end)
    :ok
  end

  defp done(attrs) do
    row = agent_session(attrs)
    {:ok, row, _} = AgentSessions.fire(row, :output_changed)
    {:ok, row, _} = AgentSessions.fire(row, :quiet)
    {:ok, row} = AgentSessions.mark_not_seen(row.id)
    row
  end

  defp card(ticket, question) do
    tickets =
      for id <- ["s-1", "s-2"] do
        Jason.encode!(%{
          id: id,
          title: "Ticket #{id}",
          issue_type: "task",
          status: "open",
          priority: 2
        })
      end

    Foreman.Beads.Projection.replace("sample", Enum.join(tickets, "\n"))

    {:ok, card} =
      Foreman.Requests.ask({"sample", ticket}, "decision", %{
        "actor" => "pi",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => question, "options" => ["A", "B"]})
      })

    card
  end

  defp next(view), do: render_hook(view, "board-key", %{action: "next"})

  test "with no cards and one Done session, n opens its peek on the Sessions page", %{conn: conn} do
    agent_session(name: "busy") |> then(&AgentSessions.fire(&1, :output_changed))
    finished = done(name: "finished-build")

    {:ok, view, _} = live(conn, "/answers")
    next(view)
    assert_redirect(view, "/sessions?peek=#{finished.id}")

    {:ok, sessions, _} = live(conn, "/sessions")
    next(sessions)
    assert_patch(sessions, "/sessions?peek=#{finished.id}")
    assert has_element?(sessions, "#peek-panel")
    assert find_live_child(sessions, "peek-session-#{finished.id}")
  end

  test "with one card and one Done session, n goes card, session, card", %{conn: conn} do
    finished = done(name: "finished-build")
    card = card("s-1", "Ship it?")

    {:ok, view, _} = live(conn, "/answers")
    next(view)
    assert_redirect(view, "/needs-you?card=#{card.id}")

    {:ok, needs_you, _} = live(conn, "/needs-you?card=#{card.id}")
    next(needs_you)
    assert_redirect(needs_you, "/sessions?peek=#{finished.id}")

    {:ok, sessions, _} = live(conn, "/sessions?peek=#{finished.id}")
    next(sessions)
    assert_redirect(sessions, "/needs-you?card=#{card.id}")
  end

  test "Done sessions follow the Sessions page order, and a seen one still marks the place", %{
    conn: conn
  } do
    zeta = done(name: "zeta", kind: "main_coordinator")
    alpha = done(name: "alpha", parent_id: zeta.id)
    beta = done(name: "beta")

    {:ok, view, _} = live(conn, "/sessions")
    assert done_strip(view) == Enum.map([zeta, alpha, beta], &"done-#{&1.id}")

    for row <- [zeta, alpha, beta, zeta] do
      next(view)
      assert_patch(view, "/sessions?peek=#{row.id}")
    end

    # Seen since its peek: n still goes on from alpha to beta.
    next(view)
    assert_patch(view, "/sessions?peek=#{alpha.id}")
    AgentSessions.mark_seen(alpha.id)
    next(view)
    assert_patch(view, "/sessions?peek=#{beta.id}")
  end

  test "n keeps the Sessions page's other address values", %{conn: conn} do
    finished = done(name: "finished-build")
    {:ok, view, _} = live(conn, "/sessions?view=grid")
    next(view)
    assert_patch(view, "/sessions?peek=#{finished.id}&view=grid")
  end

  test "cards come in Needs you's order, grouped by ticket", %{conn: conn} do
    first = card("s-1", "First?")
    other = card("s-2", "Other ticket?")
    third = card("s-1", "Same ticket as first?")

    assert Enum.map(Foreman.Requests.pending_visible(), & &1.id) == [first.id, other.id, third.id]
    {:ok, view, _} = live(conn, "/needs-you?card=#{first.id}")

    for card <- [third, other, first] do
      next(view)
      assert_patch(view, "/needs-you?card=#{card.id}")
    end
  end

  test "a peek that n opens clears Done after 2 s in a focused, visible tab", %{conn: conn} do
    finished = done(name: "finished-build")
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#done-count", "1")
    next(view)
    peek = find_live_child(view, "peek-session-#{finished.id}")
    started = System.monotonic_time(:millisecond)
    render_hook(peek, "peek-visibility", %{visible: true, focused: true})
    await(fn -> AgentSessions.get(finished.id).seen_at != nil end, started + 3_000)
    assert System.monotonic_time(:millisecond) - started >= 2_000
    await(fn -> not has_element?(view, "#done-strip") end, started + 4_000)
    # The board event of the seen write (Postgres NOTIFY does not leave the test sandbox).
    send(peek.pid, {:notification, :foreman_events, %{}})
    assert has_element?(peek, "#peek-state-label", "Idle")
  end

  test "without a focused, visible report the peek leaves Done", %{conn: conn} do
    finished = done(name: "finished-build")
    {:ok, view, _} = live(conn, "/sessions")
    next(view)
    peek = find_live_child(view, "peek-session-#{finished.id}")
    render_hook(peek, "peek-visibility", %{visible: true, focused: false})
    refute_receive :never, 2_200
    assert AgentSessions.get(finished.id).seen_at == nil
    assert has_element?(view, "#done-count", "1")
    assert has_element?(peek, "#peek-state-label", "Done")
  end

  defp done_strip(view) do
    view
    |> element("#done-sessions")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-key-row]")
    |> LazyHTML.attribute("id")
  end

  defp await(check, deadline) do
    unless check.() do
      assert System.monotonic_time(:millisecond) < deadline

      receive do
      after
        25 -> await(check, deadline)
      end
    end
  end
end
