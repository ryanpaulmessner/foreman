defmodule ForemanWeb.SessionEvidenceTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures

  setup do
    old = Application.get_env(:foreman, :pane_capture_runner)
    Application.put_env(:foreman, :pane_capture_runner, fn _, _, _ -> {"screen", 0} end)
    on_exit(fn -> Application.put_env(:foreman, :pane_capture_runner, old) end)
    Application.put_env(:foreman, :session_tree_tmux, runner: fn _, _, _ -> {"", 0} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)
    :ok
  end

  for {signal, event, rule, copy} <- [
        {"rule", :output_changed, "working", "for 2 min · screen"},
        {"screen", :quiet, nil, "for 2 min · screen"},
        {"report", :quiet, nil, "for 2 min · reported by the agent"},
        {"activity", :output_changed, nil, "output 2 min ago · activity rule"},
        {"title", :output_changed, nil, "for 2 min · terminal title"}
      ] do
    test "#{signal} #{event} evidence on detail and tree", %{conn: conn} do
      row = agent_session(kind: "epic_coordinator")
      {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)
      {:ok, row, _} = Foreman.AgentSessions.fire(row, unquote(event))
      at = DateTime.add(DateTime.utc_now(), -120)

      row
      |> Ecto.Changeset.change(
        status_signal: unquote(signal),
        status_rule: unquote(rule),
        state_at: at,
        output_at: at
      )
      |> Foreman.Repo.update!()

      {:ok, detail, _} = live(conn, "/sessions/#{row.id}")
      assert has_element?(detail, "#session-state-second", unquote(copy))
      {:ok, tree, _} = live(conn, "/sessions")
      assert has_element?(tree, "#tree-state-#{row.id}-second", unquote(copy))
    end
  end

  test "Idle has a neutral fill and the status is first when wrapping", %{conn: conn} do
    row = agent_session()
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :quiet)
    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-state-label.bg-sunken", "Idle")
    assert has_element?(view, "#session-state.flex-wrap > :first-child#session-state-label")
  end

  test "ended sessions omit evidence", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    row = row |> Ecto.Changeset.change(status_signal: "screen") |> Foreman.Repo.update!()
    row = Foreman.AgentSessions.end_session(row)
    {:ok, detail, _} = live(conn, "/sessions/#{row.id}")
    refute has_element?(detail, "#session-state-second", "screen")
    {:ok, tree, _} = live(conn, "/sessions")
    tree |> element("#show-ended-form") |> render_change(%{"ended" => "true"})
    refute has_element?(tree, "#tree-state-#{row.id}-second", "screen")
  end

  test "a failed capture marks the status stale even when tmux listing works", %{conn: conn} do
    Application.put_env(:foreman, :pane_capture_runner, fn _, _, _ -> {"denied", 1} end)

    row =
      agent_session(
        kind: "epic_coordinator",
        last_seen_at: DateTime.add(DateTime.utc_now(), -120)
      )

    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    render_async(view)

    assert has_element?(
             view,
             "#session-state-second",
             "Status from 2 min ago. The board cannot read this pane now."
           )
  end

  test "unreadable pane retains status and explains its age on both pages", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    Foreman.AgentSessions.pin(row.id)
    runner = fn _, _, _ -> {"denied", 1} end
    Application.put_env(:foreman, :session_tree_tmux, runner: runner)
    old = Application.get_env(:foreman, :session_controls_tmux)
    Application.put_env(:foreman, :session_controls_tmux, runner: runner)
    on_exit(fn -> Application.put_env(:foreman, :session_controls_tmux, old) end)
    {:ok, detail, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(detail, "#session-state-label", "Working")
    assert has_element?(detail, "#session-state-second", "The board cannot read this pane now.")
    {:ok, tree, _} = live(conn, "/sessions")

    assert has_element?(
             tree,
             "#tree-state-#{row.id}-second",
             "The board cannot read this pane now."
           )

    assert has_element?(
             tree,
             "#pinned-state-#{row.id}-second",
             "The board cannot read this pane now."
           )
  end

  for {event, reason, heading} <- [
        {:permission_prompt, "permission", "It shows a permission dialog."},
        {:asked, "input", "It asks a question with options."}
      ] do
    test "rule #{reason} panel offers only Focus terminal", %{conn: conn} do
      row = agent_session(kind: "epic_coordinator")
      {:ok, row, _} = Foreman.AgentSessions.fire(row, unquote(event))

      Foreman.Repo.insert!(%Foreman.Requests.Request{
        repo_key: "sample",
        bead_id: "s-1",
        actor: "claude",
        kind: "session_waiting",
        state: "pending",
        agent_session_id: row.id,
        facts: %{"source" => "rule", "reason" => unquote(reason)}
      })

      {:ok, view, _} = live(conn, "/sessions/#{row.id}")
      assert has_element?(view, "#session-next-step h2", unquote(heading))

      assert has_element?(
               view,
               "#session-next-step p",
               "Answer it in the terminal. The board does not type this answer."
             )

      assert has_element?(view, "#session-next-step #session-control-focus .hero-command-line")
      refute has_element?(view, "#session-next-step #session-answer")
      refute has_element?(view, "#session-control-answer")
      refute has_element?(view, "#session-answer")
    end
  end

  test "hook question keeps its existing panel and answer link", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :asked)

    Foreman.Repo.insert!(%Foreman.Requests.Request{
      repo_key: "sample",
      bead_id: "s-1",
      actor: "claude",
      kind: "session_waiting",
      state: "pending",
      agent_session_id: row.id,
      facts: %{"reason" => "input"}
    })

    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-next-step h2", "It asked you a question.")
    assert has_element?(view, "#session-next-step #session-answer", "Answer on the card")
  end

  test "a hook permission card keeps the Answer on the card row link", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :permission_prompt)

    Foreman.Repo.insert!(%Foreman.Requests.Request{
      repo_key: "sample",
      bead_id: "s-1",
      actor: "claude",
      kind: "session_waiting",
      state: "pending",
      agent_session_id: row.id,
      facts: %{"reason" => "permission"}
    })

    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-control-answer", "Answer on the card")
    refute has_element?(view, "#session-next-step", "The board does not type this answer.")
  end

  test "permission rule names the screen on detail and tree", %{conn: conn} do
    row = agent_session(kind: "epic_coordinator")
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :permission_prompt)

    row
    |> Ecto.Changeset.change(
      status_signal: "rule",
      status_rule: "bash_permission",
      state_at: DateTime.add(DateTime.utc_now(), -120)
    )
    |> Foreman.Repo.update!()

    {:ok, detail, _} = live(conn, "/sessions/#{row.id}")

    assert has_element?(
             detail,
             "#session-state-second",
             "Permission prompt · 2 min ago · seen on screen"
           )

    {:ok, tree, _} = live(conn, "/sessions")

    assert has_element?(
             tree,
             "#tree-state-#{row.id}-second",
             "Permission prompt · 2 min ago · seen on screen"
           )
  end
end
