defmodule Foreman.RestartResumeTest do
  @moduledoc """
  The banner's Resume (spec decisions 4 and 5, the state table's resuming rows): the
  runner with a fake launcher and a fake clock. Order, pace, skip, failures, a board
  restart in the middle (stored state) and a second tmux restart. No test starts an agent.
  """
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, RestartBatchRecord, RestartBatches, RestartResume}
  alias Foreman.RestartBatchRowRecord, as: Row

  @t0 ~U[2026-12-04 12:00:00.000000Z]

  setup do
    dir = Path.join(System.tmp_dir!(), "restart-resume-#{System.unique_integer([:positive])}")
    worktree = Path.join(dir, "wt")
    File.mkdir_p!(worktree)
    Application.put_env(:foreman, :pi_sessions_dir, Path.join(dir, "sessions"))
    {:ok, clock} = Agent.start_link(fn -> @t0 end)
    {:ok, results} = Agent.start_link(fn -> %{} end)

    on_exit(fn ->
      Application.delete_env(:foreman, :pi_sessions_dir)
      File.rm_rf!(dir)
    end)

    %{
      dir: dir,
      worktree: worktree,
      sessions: Path.join(dir, "sessions"),
      clock: clock,
      results: results
    }
  end

  ## Helpers

  defp claude(name, attrs \\ %{}),
    do:
      agent_session(
        Map.merge(%{name: name, harness: "claude", conversation_id: "conv-#{name}"}, attrs)
      )

  defp pi_build(c, name, attrs \\ %{}) do
    id = "pi-#{name}"
    project = "--" <> (c.worktree |> String.trim_leading("/") |> String.replace("/", "-")) <> "--"
    path = Path.join([c.sessions, project, "2026_#{id}.jsonl"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "")

    agent_session(
      Map.merge(
        %{
          name: name,
          harness: "pi",
          kind: "build",
          model: "openai-codex/gpt-6-astra",
          conversation_id: id,
          workdir: c.worktree
        },
        attrs
      )
    )
  end

  defp restart(rows, at \\ @t0) do
    {:ok, batch} = RestartBatches.restart(rows, "default", at)
    batch
  end

  # The fake launcher: tells the test, then answers what the test set for that session
  # (default: the session opens and is "starting", as the single Resume leaves it).
  defp launcher(c) do
    test = self()

    fn %AgentSession{} = session ->
      send(test, {:launch, session.name})

      case Agent.get(c.results, &Map.get(&1, session.name, :ok)) do
        :ok ->
          open(session)
          {:ok, AgentSessions.get(session.id)}

        :hang ->
          Process.sleep(:infinity)

        result ->
          result
      end
    end
  end

  defp open(session) do
    Repo.update_all(from(s in AgentSession, where: s.id == ^session.id),
      set: [ended_at: nil, state: "starting", state_at: DateTime.utc_now(), pane_id: "%9"]
    )
  end

  defp runner(c, opts \\ []) do
    opts =
      Keyword.merge(
        [
          name: :"restart_resume_#{System.unique_integer([:positive])}",
          now: fn -> Agent.get(c.clock, & &1) end,
          launcher: launcher(c),
          tick: nil
        ],
        opts
      )

    start_supervised!({RestartResume, opts}, id: opts[:name])
  end

  defp at(c, seconds),
    do: Agent.update(c.clock, fn _ -> DateTime.add(@t0, seconds * 1000, :millisecond) end)

  # One tick, then wait until every start the tick began has answered.
  defp tick(pid) do
    send(pid, :tick)
    settle(pid, 200)
  end

  defp settle(pid, 0), do: :sys.get_state(pid)

  defp settle(pid, n) do
    state = :sys.get_state(pid)

    if Enum.any?(state.starts, fn {_, v} -> v == :running end) do
      Process.sleep(5)
      settle(pid, n - 1)
    else
      state
    end
  end

  defp result(name) do
    Repo.one(
      from r in Row,
        join: s in AgentSession,
        on: s.id == r.session_id,
        join: b in RestartBatchRecord,
        on: b.id == r.batch_id,
        where: s.name == ^name,
        order_by: [desc: b.id],
        limit: 1,
        select: {r.result, r.reason}
    )
  end

  defp batch_state(batch), do: Repo.get!(RestartBatchRecord, batch.id).state
  defp working(name), do: AgentSessions.fire(AgentSessions.live_by_name(name), :output_changed)

  defp launches do
    receive do
      {:launch, name} -> [name | launches()]
    after
      0 -> []
    end
  end

  ## Tests

  test "nothing starts before Resume is pressed", c do
    batch = restart([claude("main", %{kind: "main_coordinator"}), claude("b")])
    pid = runner(c)

    for s <- [1, 5, 61, 3600] do
      at(c, s)
      tick(pid)
    end

    assert launches() == []
    assert batch_state(batch) == "offered"
    assert {:error, _} = RestartBatches.resume(-1)
  end

  test "Resume with nothing checked is refused", c do
    a = claude("a")
    batch = restart([a])
    {:ok, _} = RestartBatches.check(batch.id, a.id, false)
    assert {:error, _} = RestartBatches.resume(batch.id)
    assert batch_state(batch) == "offered"
    tick(runner(c))
    assert launches() == []
  end

  test "order and pace: main, other coordinators, builds; one starting; 2 s and 60 s", c do
    build = pi_build(c, "a-build")
    epic = claude("b-epic", %{kind: "epic_coordinator"})
    main = claude("c-main", %{kind: "main_coordinator"})
    off = pi_build(c, "d-off")
    last = claude("e-last", %{kind: "build"})
    batch = restart([build, epic, main, off, last])
    {:ok, _} = RestartBatches.check(batch.id, off.id, false)
    Agent.update(c.results, &Map.put(&1, "e-last", {:error, :workdir_gone}))
    {:ok, _} = RestartBatches.resume(batch.id)
    pid = runner(c)

    # t=0: the main coordinator starts first.
    tick(pid)
    assert launches() == ["c-main"]
    assert result("c-main") == {"starting", nil}

    # It is still starting at 5 s: nothing else starts (never two starting).
    at(c, 5)
    tick(pid)
    assert launches() == []

    # It leaves "starting" at 5 s: resumed, and the epic coordinator starts.
    {:ok, _, _} = working("c-main")
    tick(pid)
    assert result("c-main") == {"resumed", nil}
    assert launches() == ["b-epic"]

    # The epic coordinator stays starting for 60 s: "Started, not confirmed", then the build.
    at(c, 64)
    tick(pid)
    assert launches() == []
    at(c, 65)
    tick(pid)
    assert result("b-epic") == {"unconfirmed", nil}
    assert launches() == ["a-build"]

    # The build leaves "starting" 1 s later; the next one waits for 2 s after the build started.
    at(c, 66)
    {:ok, _, _} = working("a-build")
    tick(pid)
    assert result("a-build") == {"resumed", nil}
    assert launches() == []
    at(c, 67)
    tick(pid)
    assert launches() == ["e-last"]
    assert result("e-last") == {"not_resumed", "The worktree was removed."}

    # The unchecked build never starts, and the batch is done.
    assert result("d-off") == {"waiting", nil}
    assert batch_state(batch) == "done"
    at(c, 400)
    tick(pid)
    assert launches() == []
  end

  test "a failed coordinator does not stop its builds", c do
    epic = claude("epic", %{kind: "epic_coordinator"})
    build = pi_build(c, "build", %{parent_id: epic.id})
    batch = restart([epic, build])
    Agent.update(c.results, &Map.put(&1, "epic", {:error, :claude_unavailable}))
    {:ok, _} = RestartBatches.resume(batch.id)
    pid = runner(c)

    tick(pid)
    assert result("epic") == {"not_resumed", "claude was not found."}
    assert launches() == ["epic"]
    at(c, 2)
    tick(pid)
    assert launches() == ["build"]
  end

  test "a session that already runs is skipped and does not start", c do
    a = claude("a", %{kind: "main_coordinator"})
    b = claude("b")
    batch = restart([a, b])
    {:ok, _} = RestartBatches.resume(batch.id)

    # Ryan resumed b by hand before the runner reached it.
    {:ok, _, _} = AgentSessions.fire(AgentSessions.get(b.id), :resume, run: fn _, _ -> :ok end)

    pid = runner(c)
    tick(pid)
    assert launches() == ["a"]
    {:ok, _, _} = working("a")
    at(c, 3)
    tick(pid)
    assert launches() == []
    assert result("b") == {"skipped", nil}
    assert batch_state(batch) == "done"
  end

  test "a tmux error does not fail a row by itself: it waits for the 60 s rule", c do
    a = claude("a")
    batch = restart([a, claude("b")])
    Agent.update(c.results, &Map.put(&1, "a", {:error, :tmux_unavailable}))
    {:ok, _} = RestartBatches.resume(batch.id)
    pid = runner(c)

    tick(pid)
    at(c, 30)
    tick(pid)
    assert result("a") == {"starting", nil}
    at(c, 60)
    tick(pid)
    assert result("a") == {"unconfirmed", nil}
    assert launches() == ["a", "b"]
  end

  test "a Pi build whose pin is not confirmed is 'Started, not confirmed'", c do
    build = pi_build(c, "build")
    batch = restart([build])
    Agent.update(c.results, &Map.put(&1, "build", {:error, {:pin, :pin_unconfirmed}}))
    {:ok, _} = RestartBatches.resume(batch.id)
    tick(runner(c))
    assert result("build") == {"unconfirmed", "Pi did not show the model as pinned."}
  end

  describe "a board restart in the middle (stored state)" do
    setup c do
      main = claude("a-main", %{kind: "main_coordinator"})
      epic = claude("b-epic", %{kind: "epic_coordinator"})
      build = claude("c-build")
      batch = restart([main, epic, build])
      {:ok, _} = RestartBatches.resume(batch.id)
      Agent.update(c.results, &Map.put(&1, "b-epic", :hang))

      # The old board: main resumed, the epic coordinator's start was cut off.
      pid = runner(c)
      tick(pid)
      {:ok, _, _} = working("a-main")
      at(c, 3)
      send(pid, :tick)
      assert_receive {:launch, "b-epic"}
      _ = :sys.get_state(pid)
      assert result("b-epic") == {"starting", nil}
      stop_supervised!(pid_name(pid))
      launches()

      Map.merge(c, %{batch: batch, epic: epic})
    end

    test "a row that was starting is not started again; the rows left resume", c do
      at(c, 10)
      pid = runner(c)
      tick(pid)

      assert result("a-main") == {"resumed", nil}

      assert result("b-epic") ==
               {"not_resumed", "The board restarted before the start finished."}

      # Not less than 2 s after the cut-off start, then the build.
      assert launches() == ["c-build"]
      {:ok, _, _} = working("c-build")
      tick(pid)
      assert batch_state(c.batch) == "done"
    end

    test "a starting row whose session came up is resumed, not started again", c do
      open(c.epic)
      {:ok, _, _} = working("b-epic")
      at(c, 10)
      pid = runner(c)
      tick(pid)
      assert result("b-epic") == {"resumed", nil}
      assert launches() == ["c-build"]
    end

    test "a starting row whose session is still starting keeps the 60 s rule", c do
      open(c.epic)
      at(c, 10)
      pid = runner(c)
      tick(pid)
      assert result("b-epic") == {"starting", nil}
      assert launches() == []
      at(c, 63)
      tick(pid)
      assert result("b-epic") == {"unconfirmed", nil}
      assert launches() == ["c-build"]
    end
  end

  defp pid_name(pid), do: Process.info(pid, :registered_name) |> elem(1)

  test "a second tmux restart while resuming: interrupted, a new batch, nothing more starts", c do
    a = claude("a", %{kind: "main_coordinator"})
    b = claude("b")
    batch = restart([a, b])
    {:ok, _} = RestartBatches.resume(batch.id)
    pid = runner(c)
    tick(pid)
    assert launches() == ["a"]

    # tmux restarts again: a (now live) ends with it.
    second = restart([AgentSessions.get(a.id)], DateTime.add(@t0, 30))
    assert batch_state(batch) == "interrupted"
    assert second.state == "offered"
    assert RestartBatches.current(now: DateTime.add(@t0, 31)).id == second.id

    at(c, 30)
    tick(pid)
    at(c, 120)
    tick(pid)
    assert launches() == []
    assert result("b") == {"waiting", nil}
  end

  test "a session ended by a restart has no stored pane id (fm-eww.6)" do
    a = claude("a", %{pane_id: "%3"})
    restart([a])
    assert %{end_reason: "restart", pane_id: nil} = AgentSessions.get(a.id)
  end

  test "the banner start clears an old-server pane id left by a restart before fm-eww.6", c do
    a = claude("a", %{pane_id: "%3"})
    batch = restart([a])

    # A row ended in a restart by the code before fm-eww.6 kept its pane id.
    Repo.update_all(from(s in AgentSession, where: s.id == ^a.id), set: [pane_id: "%3"])
    {:ok, _} = RestartBatches.resume(batch.id)
    Agent.update(c.results, &Map.put(&1, "a", :hang))
    pid = runner(c)
    send(pid, :tick)
    assert_receive {:launch, "a"}
    assert AgentSessions.get(a.id).pane_id == nil
  end

  describe "the default start (the single Resume, unchanged)" do
    setup c do
      bin = Path.join(c.dir, "bin")
      File.mkdir_p!(bin)

      for name <- ~w(pi claude) do
        File.write!(Path.join(bin, name), "#!/bin/sh\nexit 0\n")
        File.chmod!(Path.join(bin, name), 0o700)
      end

      {:ok, tmux} = Agent.start_link(fn -> %{calls: [], pinned: false} end)

      runner =
        fn "tmux", args, _ ->
          Agent.get_and_update(tmux, fn s ->
            s = %{s | calls: s.calls ++ [args]}

            cond do
              "list-panes" in args ->
                {{"", 0}, s}

              Enum.any?(args, &(&1 in ~w(new-session new-window split-window))) ->
                {{"%42\n", 0}, s}

              "display-message" in args ->
                {{"pi\n", 0}, s}

              "capture-pane" in args ->
                footer = if s.pinned, do: "Bifrost · pinned", else: "Bifrost"
                {{"───\n\n───\n#{footer} openai-codex/gpt-6-astra", 0}, s}

              "/bifrost pin" in args ->
                {{"", 0}, %{s | pinned: true}}

              true ->
                {{"", 0}, s}
            end
          end)
        end
        |> Foreman.TestPromptBox.wrap()

      Application.put_env(:foreman, :session_controls_tmux,
        runner: runner,
        executables: %{"pi" => Path.join(bin, "pi"), "claude" => Path.join(bin, "claude")},
        poll_delay: 0,
        key_delay: 0
      )

      on_exit(fn ->
        Application.put_env(:foreman, :session_controls_tmux,
          runner: &Foreman.TestTmux.no_panes/3
        )
      end)

      %{tmux: tmux}
    end

    test "a Pi build resumes on its stored model and is pinned", c do
      build = pi_build(c, "build")
      restart([build])
      dead = AgentSessions.get(build.id)

      assert {:ok, row} = RestartResume.launch(dead)
      assert row.ended_at == nil
      calls = Agent.get(c.tmux, & &1.calls)
      opened = Enum.find(calls, &("new-session" in &1 or "new-window" in &1))
      line = List.last(opened)
      assert line =~ "--model"
      assert line =~ "openai-codex/gpt-6-astra"
      assert line =~ "--session-id"
      assert Enum.any?(calls, &("/bifrost pin" in &1))
      assert Agent.get(c.tmux, & &1.pinned)
    end

    test "a Claude coordinator resumes with the single Resume's command line", c do
      main =
        claude("main", %{kind: "main_coordinator", workdir: c.worktree, model: "claude-opus-5-5"})

      restart([main])

      assert {:ok, row} = RestartResume.launch(AgentSessions.get(main.id))
      assert row.ended_at == nil
      calls = Agent.get(c.tmux, & &1.calls)
      line = calls |> Enum.find(&("new-session" in &1 or "new-window" in &1)) |> List.last()
      assert line =~ "--resume"
      refute line =~ "--settings"
      refute Enum.any?(calls, &("/bifrost pin" in &1))
    end

    test "which sessions are pinned" do
      assert RestartResume.pinned?(%{harness: "pi", kind: "build", model: "m"})
      refute RestartResume.pinned?(%{harness: "pi", kind: "build", model: nil})
      refute RestartResume.pinned?(%{harness: "claude", kind: "build", model: "m"})
    end
  end

  test "what a starting row's observations mean" do
    live = %AgentSession{ended_at: nil, state: "working"}
    up = %AgentSession{ended_at: nil, state: "starting"}
    dead = %AgentSession{id: Ecto.UUID.generate(), ended_at: @t0, state: "ended"}
    t = 60_000

    assert RestartResume.outcome(:running, dead, 59_999, t) == :wait
    assert RestartResume.outcome(:running, up, 60_000, t) == {:timeout, nil}
    assert RestartResume.outcome({:done, {:ok, live}}, live, 10, t) == {:live, nil}
    assert RestartResume.outcome({:done, {:ok, up}}, up, 10, t) == :wait

    assert RestartResume.outcome({:done, {:ok, up}}, dead, 10, t) ==
             {:failed, "It ended while starting."}

    assert RestartResume.outcome({:done, {:error, :tmux_unavailable}}, dead, 10, t) == :wait

    assert RestartResume.outcome({:done, {:error, :pi_unavailable}}, dead, 10, t) ==
             {:failed, "pi was not found."}

    assert {:pin_unconfirmed, _} =
             RestartResume.outcome({:done, {:error, {:pin, :pin_unconfirmed}}}, live, 10, t)

    # After a board restart this process does not know the start: the session decides.
    assert RestartResume.outcome(nil, live, 10, t) == {:live, nil}
    assert RestartResume.outcome(nil, up, 10, t) == :wait

    assert RestartResume.outcome(nil, dead, 10, t) ==
             {:failed, "The board restarted before the start finished."}
  end

  test "a start that answers after the 60 s rule changes nothing", c do
    a = claude("a")
    batch = restart([a, claude("b", %{conversation_id: nil})])
    {:ok, _} = RestartBatches.resume(batch.id)
    test = self()

    launcher = fn session ->
      send(test, {:launch, session.name, self()})

      receive do
        :go -> {:ok, session}
      end
    end

    pid = runner(c, launcher: launcher)
    send(pid, :tick)
    assert_receive {:launch, "a", task}
    at(c, 61)
    tick(pid)
    assert result("a") == {"unconfirmed", nil}
    send(task, :go)
    _ = :sys.get_state(pid)
    Process.sleep(20)
    state = :sys.get_state(pid)
    assert state.starts == %{}
    assert result("a") == {"unconfirmed", nil}
  end

  test "an error in a pass does not stop the runner", c do
    batch = restart([claude("a")])
    {:ok, _} = RestartBatches.resume(batch.id)
    pid = runner(c, now: fn -> raise "clock down" end)
    ref = Process.monitor(pid)
    ExUnit.CaptureLog.capture_log(fn -> tick(pid) end)
    refute_received {:DOWN, ^ref, _, _, _}
    assert launches() == []
  end

  test "the stored rules refuse a second start and a second starting row" do
    a = claude("a")
    b = claude("b")
    batch = restart([a, b])
    assert {:error, :not_resuming} = RestartBatches.start_row(batch.id, a.id, @t0)
    {:ok, _} = RestartBatches.resume(batch.id)
    assert {:ok, _} = RestartBatches.start_row(batch.id, a.id, @t0)
    assert {:error, :busy} = RestartBatches.start_row(batch.id, b.id, @t0)
    {:ok, _} = RestartBatches.finish_row(batch.id, a.id, :failed, "x")
    assert {:error, _} = RestartBatches.start_row(batch.id, a.id, @t0)
    assert {:error, :unchanged} = RestartBatches.finish_row(batch.id, a.id, :live, nil)
    assert {:error, _} = RestartBatches.check(batch.id, b.id, false)

    assert_raise Postgrex.Error, fn ->
      Repo.update_all(from(r in Row, where: r.batch_id == ^batch.id), set: [result: "starting"])
    end
  end
end
