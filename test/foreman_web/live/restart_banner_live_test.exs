defmodule ForemanWeb.RestartBannerLiveTest do
  @moduledoc "The Sessions page restart banner (spec decisions 3 and 5: offered, resuming, done)."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  import Ecto.Query
  alias Foreman.{AgentSessions, RestartBatchRecord, RestartBatches, Repo}
  alias Foreman.RestartBatchRowRecord, as: Row

  setup do
    Application.put_env(:foreman, :session_tree_tmux, runner: fn _, _, _ -> {"", 0} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)
    :ok
  end

  defp claude(name, attrs \\ %{}),
    do:
      agent_session(
        Map.merge(
          %{
            name: name,
            harness: "claude",
            model: "claude-opus-5-5",
            conversation_id: "conv-#{name}",
            project: "foreman",
            ticket: "fm-#{name}"
          },
          attrs
        )
      )

  defp restart(rows) do
    {:ok, batch} = RestartBatches.restart(rows, "default", DateTime.utc_now())
    batch
  end

  test "no open batch shows no banner", %{conn: conn} do
    claude("a")
    {:ok, view, _} = live(conn, "/sessions")
    refute has_element?(view, "#restart-banner")
  end

  test "offered: one row per session with its details, default checks and reasons", %{conn: conn} do
    main = claude("main", %{kind: "main_coordinator", ticket: nil, project: nil})
    {:ok, _, _} = AgentSessions.fire(main, :output_changed)

    paid =
      agent_session(
        name: "paid",
        harness: "pi",
        model: "anthropic/claude-opus-5-5",
        conversation_id: nil,
        ticket: "fm-1"
      )

    none = claude("none", %{conversation_id: nil})
    batch = restart([main, none, paid])

    # The paid row cannot resume here (no Pi session id): it shows the existing reason.
    {:ok, view, _} = live(conn, "/sessions")

    assert has_element?(view, "#restart-banner", "3 sessions ended when tmux restarted")
    assert has_element?(view, "#restart-row-#{main.id}", "main")
    assert has_element?(view, "#restart-row-#{main.id}", "claude · claude-opus-5-5")
    assert has_element?(view, "#restart-row-#{main.id}", "Working")
    assert has_element?(view, "#restart-check-#{main.id}[checked]")
    assert has_element?(view, "#restart-row-#{paid.id}", "fm-1")
    refute has_element?(view, "#restart-check-#{none.id}")

    assert has_element?(
             view,
             "#restart-row-#{none.id}",
             "The board has no conversation id for it."
           )

    assert has_element?(view, "#restart-resume:not([disabled])", "Resume 1 session")
    assert batch.state == "offered"
  end

  describe "with a Pi session file" do
    setup do
      dir = Path.join(System.tmp_dir!(), "restart-banner-#{System.unique_integer([:positive])}")
      worktree = Path.join(dir, "wt")
      project = "--" <> (worktree |> String.trim_leading("/") |> String.replace("/", "-")) <> "--"
      File.mkdir_p!(Path.join([dir, "sessions", project]))
      File.write!(Path.join([dir, "sessions", project, "x_p1.jsonl"]), "")
      File.mkdir_p!(worktree)
      Application.put_env(:foreman, :pi_sessions_dir, Path.join(dir, "sessions"))

      on_exit(fn ->
        Application.delete_env(:foreman, :pi_sessions_dir)
        File.rm_rf!(dir)
      end)

      %{worktree: worktree}
    end

    test "a paid model and an old idle session are not checked and say why; a check is stored",
         %{conn: conn, worktree: worktree} do
      paid =
        agent_session(
          name: "paid",
          harness: "pi",
          model: "anthropic/claude-opus-5-5",
          conversation_id: "p1",
          workdir: worktree
        )

      idle = claude("idle", %{kind: "epic_coordinator"})
      old = DateTime.add(DateTime.utc_now(), -3 * 86_400)
      {:ok, _, _} = AgentSessions.fire(idle, :output_changed, at: old)
      {:ok, idle, _} = AgentSessions.fire(idle, :quiet, at: old)
      ok = claude("ok")
      batch = restart([ok, idle, paid])

      {:ok, view, _} = live(conn, "/sessions")
      refute has_element?(view, "#restart-check-#{paid.id}[checked]")
      assert has_element?(view, "#restart-row-#{paid.id}", "not checked: paid model")
      refute has_element?(view, "#restart-check-#{idle.id}[checked]")
      assert has_element?(view, "#restart-row-#{idle.id}", "not checked: idle for more than 24 h")
      assert has_element?(view, "#restart-resume", "Resume 1 session")

      view |> element("#restart-check-#{paid.id}") |> render_click()
      assert has_element?(view, "#restart-check-#{paid.id}[checked]")
      assert has_element?(view, "#restart-row-#{paid.id}", "paid model")
      assert has_element?(view, "#restart-resume", "Resume 2 sessions")

      # A board restart reads the same checks back.
      {:ok, again, _} = live(conn, "/sessions")
      assert has_element?(again, "#restart-check-#{paid.id}[checked]")
      assert Enum.find(RestartBatches.rows(batch), &(&1.session.id == paid.id)).checked
    end
  end

  test "nothing can resume: the reasons and Dismiss, no Resume button", %{conn: conn} do
    a = claude("a", %{conversation_id: nil})
    b = agent_session(name: "b", harness: "pi", conversation_id: nil)
    restart([a, b])
    {:ok, view, _} = live(conn, "/sessions")

    assert has_element?(view, "#restart-banner", "None of them can resume.")
    assert has_element?(view, "#restart-row-#{b.id}", "No Pi session id was recorded at launch.")
    refute has_element?(view, "#restart-resume")
    assert has_element?(view, "#restart-dismiss")
  end

  test "nothing checked: the button is off and reads Resume 0 sessions", %{conn: conn} do
    a = claude("a")
    b = claude("b")
    batch = restart([a, b])
    {:ok, _} = RestartBatches.check(batch.id, a.id, false)
    {:ok, _} = RestartBatches.check(batch.id, b.id, false)
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#restart-resume[disabled]", "Resume 0 sessions")
  end

  test "Dismiss closes the banner; the sessions keep their own Resume", %{conn: conn} do
    a = claude("a")
    b = claude("b")
    restart([a, b])
    {:ok, view, _} = live(conn, "/sessions")

    view |> element("#restart-dismiss") |> render_click()
    refute has_element?(view, "#restart-banner")

    view |> element("#show-ended-form") |> render_change(%{"ended" => "true"})
    assert has_element?(view, "#session-link-#{a.id}")
    assert AgentSessions.get(a.id).state == "ended"
  end

  # Writes stored results as the runner would leave them.
  defp results(batch, state, by_session) do
    Repo.update_all(from(b in RestartBatchRecord, where: b.id == ^batch.id), set: [state: state])

    for {session, {result, reason}} <- by_session do
      Repo.update_all(
        from(r in Row, where: r.batch_id == ^batch.id and r.session_id == ^session.id),
        set: [result: result, reason: reason, started_at: DateTime.utc_now()]
      )
    end
  end

  test "Resume: the checked rows resume; the button becomes the progress line", %{conn: conn} do
    a = claude("a", %{kind: "main_coordinator"})
    b = claude("b")
    off = claude("off")
    none = claude("none", %{conversation_id: nil})
    batch = restart([a, b, off, none])
    {:ok, _} = RestartBatches.check(batch.id, off.id, false)
    {:ok, view, _} = live(conn, "/sessions")

    view |> element("#restart-resume", "Resume 2 sessions") |> render_click()

    assert Repo.get!(RestartBatchRecord, batch.id).state == "resuming"
    assert has_element?(view, "#restart-progress", "Resuming 1 of 2…")
    refute has_element?(view, "#restart-resume")
    refute has_element?(view, "#restart-dismiss")
    refute has_element?(view, "#restart-rows input[type=checkbox]")
    assert has_element?(view, "#restart-result-#{a.id}", "Waiting")
    assert has_element?(view, "#restart-result-#{b.id}", "Waiting")
    # Only the chosen rows stay.
    refute has_element?(view, "#restart-row-#{off.id}")
    refute has_element?(view, "#restart-row-#{none.id}")
  end

  test "Resume with nothing checked is refused", %{conn: conn} do
    a = claude("a")
    batch = restart([a, claude("b", %{conversation_id: nil})])
    {:ok, view, _} = live(conn, "/sessions")
    {:ok, _} = RestartBatches.check(batch.id, a.id, false)
    render_click(view, "restart-resume", %{})
    assert Repo.get!(RestartBatchRecord, batch.id).state == "offered"
  end

  test "resuming: each row shows its result", %{conn: conn} do
    rows = for n <- ~w(a b c d e f), do: claude(n)
    [a, b, c, d, e, f] = rows
    batch = restart(rows)

    results(batch, "resuming", [
      {a, {"resumed", nil}},
      {b, {"not_resumed", "The worktree was removed."}},
      {c, {"unconfirmed", nil}},
      {d, {"skipped", nil}},
      {e, {"starting", nil}}
    ])

    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#restart-progress", "Resuming 5 of 6…")
    assert has_element?(view, "#restart-result-#{a.id}", "Resumed")
    assert has_element?(view, "#restart-result-#{b.id}", "Not resumed: The worktree was removed.")
    assert has_element?(view, "#restart-result-#{c.id}", "Started, not confirmed")
    assert has_element?(view, "#restart-result-#{d.id}", "Skipped: already running")
    assert has_element?(view, "#restart-result-#{e.id}", "Starting…")
    assert has_element?(view, "#restart-result-#{f.id}", "Waiting")
  end

  test "done: the counts and Dismiss", %{conn: conn} do
    rows = for n <- ~w(a b c d e), do: claude(n)
    [a, b, c, d, e] = rows
    batch = restart(rows)

    results(batch, "done", [
      {a, {"resumed", nil}},
      {b, {"resumed", nil}},
      {c, {"not_resumed", "claude was not found."}},
      {d, {"skipped", nil}},
      {e, {"unconfirmed", "Pi did not show the model as pinned."}}
    ])

    {:ok, view, _} = live(conn, "/sessions")

    assert has_element?(
             view,
             "#restart-done",
             "2 resumed, 1 skipped, 1 not confirmed, 1 not resumed."
           )

    assert has_element?(
             view,
             "#restart-result-#{e.id}",
             "Started, not confirmed: Pi did not show the model as pinned."
           )

    refute has_element?(view, "#restart-progress")
    view |> element("#restart-dismiss") |> render_click()
    refute has_element?(view, "#restart-banner")
    assert Repo.get!(RestartBatchRecord, batch.id).state == "dismissed"
  end

  test "done with every row resumed: the plain counts", %{conn: conn} do
    a = claude("a")
    batch = restart([a, claude("b", %{conversation_id: nil})])
    results(batch, "done", [{a, {"resumed", nil}}])
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#restart-done", "1 resumed, 0 not resumed.")
  end

  test "a second tmux restart while resuming: the new batch is offered", %{conn: conn} do
    a = claude("a")
    b = claude("b")
    batch = restart([a, b])
    results(batch, "resuming", [{a, {"resumed", nil}}])
    {:ok, _, _} = AgentSessions.fire(AgentSessions.get(a.id), :resume, run: fn _, _ -> :ok end)
    {:ok, view, _} = live(conn, "/sessions")
    assert has_element?(view, "#restart-progress")

    second = restart([AgentSessions.get(a.id)])
    assert Repo.get!(RestartBatchRecord, batch.id).state == "interrupted"
    send(view.pid, {:notification, :foreman_events, nil})

    assert has_element?(view, "#restart-banner", "1 session ended when tmux restarted")
    assert has_element?(view, "#restart-check-#{a.id}[checked]")
    refute has_element?(view, "#restart-row-#{b.id}")
    assert has_element?(view, "#restart-resume", "Resume 1 session")
    assert second.state == "offered"
  end

  test "the agent text: harness and model, or the harness alone when the model is not known",
       %{conn: conn} do
    # The board's own launch path: a main coordinator it starts has no model on its row.
    {:ok, planning, :fresh} =
      Foreman.Sessions.prepare_coordinator(:fresh, workdir: System.tmp_dir!())

    main = AgentSessions.get(planning.session_id)
    assert %{kind: "main_coordinator", model: nil} = main
    epic = claude("epic", %{kind: "epic_coordinator"})
    restart([main, epic])

    {:ok, view, _} = live(conn, "/sessions")

    agent = fn id ->
      view
      |> element("#restart-agent-#{id}")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.text()
      |> String.trim()
    end

    assert agent.(main.id) == "claude"
    assert has_element?(view, "#restart-agent-#{main.id}[title='claude']")
    assert agent.(epic.id) == "claude · claude-opus-5-5"
    refute has_element?(view, "#restart-banner", "model unknown")
  end

  test "the banner sits above the Pinned, Waiting and Done strips", %{conn: conn} do
    restart([claude("a"), claude("b")])
    pinned = claude("pinned")
    {:ok, _} = AgentSessions.pin(pinned.id)
    waiting = claude("waiting")
    {:ok, _, _} = AgentSessions.fire(waiting, :asked)
    done = claude("done")

    done
    |> Ecto.Changeset.change(state: "idle", finished_at: done.state_at)
    |> Foreman.Repo.update!()

    {:ok, view, _} = live(conn, "/sessions")
    html = render(view)

    positions =
      for id <- ~w(restart-banner pinned-group waiting-strip done-strip all-sessions) do
        assert has_element?(view, "##{id}")
        :binary.match(html, ~s(id="#{id}")) |> elem(0)
      end

    assert positions == Enum.sort(positions)
  end
end
