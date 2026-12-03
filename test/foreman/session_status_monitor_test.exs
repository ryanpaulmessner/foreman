defmodule Foreman.SessionStatusMonitorTest do
  use Foreman.DataCase, async: false
  alias Foreman.{AgentSessions, SessionTargets, SessionTmux}

  @now ~U[2026-12-03 12:00:00.000000Z]

  defp session(name \\ "claude", attrs \\ %{}) do
    {:ok, row} =
      AgentSessions.create(
        Map.merge(
          %{
            name: name,
            kind: "build",
            harness: "claude",
            tmux_server: "default",
            pane_id: "%1",
            last_seen_at: @now
          },
          attrs
        )
      )

    row
  end

  defp tick(history, title, mark, opts \\ []) do
    parent = self()

    screen =
      Keyword.get(opts, :screen, File.read!("test/fixtures/session_status/idle_after_turn.txt"))

    runner = fn _, args, _ ->
      send(parent, {:tmux, args})

      cond do
        "list-panes" in args ->
          {"%1\t@1\twork\tclaude\t1\t\t\t#{mark}\t1\t0\t0,0\t#{title}\tclaude\n", 0}

        "capture-pane" in args ->
          {screen, 0}
      end
    end

    Foreman.Sessions.reconcile(history, Keyword.merge([runner: runner, now: @now], opts))
  end

  test "working to a prompt box fires quiet only on the second read" do
    row = session()
    history = tick(%{}, "⠋ Example", "1")
    assert AgentSessions.get(row.id).state == "working"
    history = tick(history, "✳ Example", "2")
    assert AgentSessions.get(row.id).state == "working"
    _history = tick(history, "✳ Example", "2")
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).status_signal == "screen"
  end

  for {fixture, waiting} <- [
        {"bash_permission", "waiting.permission"},
        {"question", "waiting.question"}
      ] do
    test "#{fixture} waits without a card and clears after two reads" do
      row = session()
      screen = File.read!("test/fixtures/session_status/#{unquote(fixture)}.txt")
      history = tick(%{}, "✳ Example", "1", screen: screen)
      assert AgentSessions.get(row.id).state == unquote(waiting)
      assert AgentSessions.get(row.id).status_signal == "rule"
      assert AgentSessions.open_cards(row.id) == []
      history = tick(history, "✳ Example", "2")
      assert AgentSessions.get(row.id).state == unquote(waiting)
      _history = tick(history, "✳ Example", "2")
      assert AgentSessions.get(row.id).state == "idle"
      assert AgentSessions.get(row.id).status_rule == nil
    end
  end

  test "ten working sessions over one hundred ticks make no row updates" do
    for n <- 1..10 do
      row = session("claude#{n}", %{pane_id: "%#{n}"})
      AgentSessions.fire(row, :output_changed)

      row
      |> Ecto.Changeset.change(status_signal: "rule", status_rule: "working")
      |> Repo.update!()
    end

    parent = self()
    handler = "status-writes-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "UPDATE \"agent_sessions\""),
          do: send(parent, :session_write)
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    runner = fn _, args, _ ->
      send(parent, {:tmux, args})

      if "capture-pane" in args do
        {File.read!("test/fixtures/session_status/working_spinner.txt"), 0}
      else
        {Enum.map_join(1..10, "\n", fn n ->
           "%#{n}\t@#{n}\twork\tclaude#{n}\t1\t\t\t#{System.unique_integer([:positive])}\t1\t0\t0,0\t✳ Example\tclaude"
         end), 0}
      end
    end

    Enum.reduce(1..100, %{}, fn _, history ->
      Foreman.Sessions.reconcile(history, runner: runner, now: @now)
    end)

    refute_received :session_write
    commands = calls()
    assert length(commands) == 1_100
    assert Enum.count(commands, &("list-panes" in &1)) == 100
    assert Enum.count(commands, &("capture-pane" in &1)) == 1_000
  end

  test "ten sessions over one hundred ticks read saved captures only once per session" do
    for n <- 1..10, do: session("cost#{n}", %{pane_id: "%#{n}"})
    parent = self()
    handler = "capture-reads-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "SELECT") and
             String.contains?(meta.query, "FROM \"session_captures\"") do
          send(parent, :capture_read)
        end

        if String.starts_with?(meta.query, "INSERT INTO \"session_captures\""),
          do: send(parent, :capture_write)
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    Enum.reduce(1..100, %{}, fn tick, history ->
      runner = fn _, args, _ ->
        if "capture-pane" in args do
          {"Working #{tick}", 0}
        else
          {Enum.map_join(1..10, "\n", fn n ->
             "%#{n}\t@#{n}\twork\tcost#{n}\t1\t\t\t#{tick}\t1\t0\t0,0\t⠋ Working\tclaude"
           end), 0}
        end
      end

      Foreman.Sessions.reconcile(history, runner: runner, now: DateTime.add(@now, tick * 3))
    end)

    assert count_received(:capture_read) == 10
    assert count_received(:capture_write) == 50
  end

  for {name, harness, command} <- [{"Pi", "pi", "pi"}, {"shell", "claude", "sh"}] do
    test "a working #{name} over one hundred ticks captures only on the minute", _ do
      row = session(unquote(name), %{harness: unquote(harness)})
      parent = self()

      Enum.reduce(1..100, %{}, fn tick, history ->
        runner = fn _, args, _ ->
          send(parent, {:tmux, args})

          if "list-panes" in args,
            do: {"%1\t@1\twork\tagent\t1\t\t\t#{tick}\t1\t0\t0,0\t\t#{unquote(command)}\n", 0},
            else: {"screen #{tick}", 0}
        end

        Foreman.Sessions.reconcile(history, runner: runner, now: DateTime.add(@now, tick * 3))
      end)

      commands = calls()
      assert Enum.count(commands, &("list-panes" in &1)) == 100
      assert Enum.count(commands, &("capture-pane" in &1)) == 5
      assert length(commands) == 105
      assert AgentSessions.get(row.id).state == "working"
      assert %{output: "screen 81"} = Foreman.SessionCaptures.get(row.id)
    end
  end

  test "the monitor saves changed output at most once per minute, reusing status reads" do
    row = session()
    history = tick(%{}, "⠋ Example", "1", screen: "first")
    assert %{output: "first", captured_at: @now} = Foreman.SessionCaptures.get(row.id)
    assert length(calls()) == 2

    history = tick(history, "⠋ Example", "2", screen: "second", now: DateTime.add(@now, 59))
    assert %{output: "first"} = Foreman.SessionCaptures.get(row.id)
    assert length(calls()) == 2

    tick(history, "⠋ Example", "2", screen: "second", now: DateTime.add(@now, 60))
    assert %{output: "second", reason: "poll"} = Foreman.SessionCaptures.get(row.id)
    assert length(calls()) == 2
  end

  test "ten idle sessions for ten minutes cause no saves after their initial screen" do
    screen = File.read!("test/fixtures/session_status/idle_after_turn.txt")

    rows = for n <- 1..10, do: session("idle#{n}", %{pane_id: "%#{n}"})

    runner = fn _, args, _ ->
      if "capture-pane" in args do
        {screen, 0}
      else
        {Enum.map_join(1..10, "\n", fn n ->
           "%#{n}\t@#{n}\twork\tidle#{n}\t1\t\t\t1\t1\t0\t0,0\t✳ Example\tclaude"
         end), 0}
      end
    end

    history = Foreman.Sessions.reconcile(%{}, runner: runner, now: @now)
    parent = self()
    handler = "capture-writes-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "INSERT INTO \"session_captures\""),
          do: send(parent, :capture_write)
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    Enum.reduce(1..200, history, fn tick, history ->
      Foreman.Sessions.reconcile(history, runner: runner, now: DateTime.add(@now, tick * 3))
    end)

    refute_received :capture_write
    for row <- rows, do: assert(Foreman.SessionCaptures.get(row.id).captured_at == @now)
  end

  for source <- [:exit, :stop, :park] do
    test "monitor cannot replace a #{source} screen" do
      row = session()
      history = tick(%{}, "⠋ Example", "1", screen: "first")
      Foreman.SessionCaptures.save(row.id, "final", unquote(source), DateTime.add(@now, 30))
      tick(history, "⠋ Example", "2", screen: "later", now: DateTime.add(@now, 60))
      assert %{output: "final"} = Foreman.SessionCaptures.get(row.id)
    end
  end

  test "a changed Pi screen observed during the limit is saved when the minute is up" do
    row = session("pi", %{harness: "pi"})
    history = tick(%{}, "Pi", "1", screen: "first")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "Pi", "2", screen: "second", now: DateTime.add(@now, 59))
    assert Enum.count(calls(), &("capture-pane" in &1)) == 0
    tick(history, "Pi", "2", screen: "second", now: DateTime.add(@now, 60))
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    assert %{output: "second"} = Foreman.SessionCaptures.get(row.id)
  end

  test "a Pi session saves its screen without a status capture" do
    row = session("pi", %{harness: "pi"})
    tick(%{}, "Pi", "1", screen: "pi screen")
    assert %{output: "pi screen"} = Foreman.SessionCaptures.get(row.id)
    assert length(calls()) == 2
  end

  test "a missing pane ends the session" do
    row = session()
    history = tick(%{}, "⠋ Example", "1")
    Foreman.Sessions.reconcile(history, runner: fn _, _, _ -> {"", 0} end)
    assert AgentSessions.get(row.id).state == "ended"
  end

  test "a spinner between identical idle titles invalidates the old screen" do
    row = session()

    history =
      tick(%{}, "✳ Example", "1", screen: File.read!("test/fixtures/session_status/question.txt"))

    history = tick(history, "⠋ Example", "1")
    history = tick(history, "✳ Example", "1")
    _history = tick(history, "✳ Example", "1")
    assert AgentSessions.get(row.id).state == "idle"
  end

  test "working and unconfirmed idle capture even without mark changes" do
    session()
    screen = File.read!("test/fixtures/session_status/working_spinner.txt")
    history = tick(%{}, "✳ Example", "1", screen: screen)
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "✳ Example", "1", screen: screen)
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "✳ Example", "1")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "✳ Example", "1")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "✳ Renamed", "1")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 0
    _history = tick(history, "✳ Renamed", "2")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
  end

  test "confirmed waiting reuses its screen until the mark changes" do
    row = session()
    screen = File.read!("test/fixtures/session_status/bash_permission.txt")
    history = tick(%{}, "✳ Example", "1", screen: screen)
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    history = tick(history, "✳ Renamed", "1")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 0
    assert AgentSessions.get(row.id).state == "waiting.permission"
    history = tick(history, "✳ Renamed", "2")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    assert AgentSessions.get(row.id).state == "waiting.permission"
    tick(history, "✳ Renamed", "2")
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
    assert AgentSessions.get(row.id).state == "idle"
  end

  test "an idle prompt stays idle while shell output changes the mark" do
    row = session()
    history = tick(%{}, "✳ Example", "1")
    history = tick(history, "✳ Example", "2")

    Enum.reduce(3..10, history, fn n, history ->
      history = tick(history, "✳ Example", to_string(n))
      assert AgentSessions.get(row.id).state == "idle"
      assert AgentSessions.get(row.id).status_signal == "screen"
      history
    end)
  end

  test "a tmux error changes neither status nor confirmation history" do
    row = session()
    history = tick(%{}, "⠋ Example", "1")
    before = AgentSessions.get(row.id)

    assert Foreman.Sessions.reconcile(history, runner: fn _, _, _ -> {"unavailable", 1} end) ==
             history

    assert AgentSessions.get(row.id) == before

    runner = fn _, args, _ ->
      if "list-panes" in args,
        do: {"%1\t@1\twork\tclaude\t1\t\t\t2\t1\t0\t0,0\t✳ Example\tclaude\n", 0},
        else: {"unavailable", 1}
    end

    assert Foreman.Sessions.reconcile(history, runner: runner, now: @now) == history
    assert AgentSessions.get(row.id) == before
  end

  test "a failed screen read does not stop Pi activity observation" do
    row = session("pi", %{harness: "pi"})

    runner = fn _, args, _ ->
      if "list-panes" in args,
        do: {"%1\t@1\twork\tpi\t1\t\t\t1\t1\t0\t0,0\tPi\tpi\n", 0},
        else: {"unavailable", 1}
    end

    Foreman.Sessions.reconcile(%{}, runner: runner, now: @now)
    assert AgentSessions.get(row.id).state == "working"
    assert Foreman.SessionCaptures.get(row.id) == nil
  end

  test "other programs keep the 120 second activity rule" do
    row = session("other", %{harness: nil})
    history = tick(%{}, "✳ Example", "1")
    assert AgentSessions.get(row.id).state == "working"
    history = tick(history, "✳ Example", "1", now: DateTime.add(@now, 119))
    assert AgentSessions.get(row.id).state == "working"
    _history = tick(history, "✳ Example", "1", now: DateTime.add(@now, 120))
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).status_signal == "activity"
    assert Enum.count(calls(), &("capture-pane" in &1)) == 1
  end

  test "a waiting report clears on the second conflicting screen read, not the third" do
    row = session()

    history =
      tick(%{}, "✳ Example", "1", screen: File.read!("test/fixtures/session_status/question.txt"))

    row = AgentSessions.get(row.id)

    row
    |> Ecto.Changeset.change(
      report_state: "waiting.question",
      report_seq: 1,
      report_at: DateTime.add(@now, 1)
    )
    |> Repo.update!()

    history = tick(history, "✳ Example", "1", now: DateTime.add(@now, 2))
    history = tick(history, "✳ Example", "2", now: DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).state == "waiting.question"
    _history = tick(history, "✳ Example", "2", now: DateTime.add(@now, 6))
    assert AgentSessions.get(row.id).state == "idle"
  end

  test "a newer report arriving during capture cannot be overwritten by the old observation" do
    row = session()

    runner = fn _, args, _ ->
      if "list-panes" in args do
        {"%1\t@1\twork\tclaude\t1\t\t\t1\t1\t0\t0,0\t✳ Example\tclaude\n", 0}
      else
        AgentSessions.get(row.id)
        |> Ecto.Changeset.change(
          report_state: "working",
          report_seq: 1,
          report_at: @now,
          status_signal: "report"
        )
        |> Repo.update!()

        {File.read!("test/fixtures/session_status/question.txt"), 0}
      end
    end

    Foreman.Sessions.reconcile(%{}, runner: runner, now: @now)
    assert AgentSessions.get(row.id).status_signal == "report"
    assert AgentSessions.get(row.id).state == "starting"
  end

  test "stored report survives one conflicting read and yields on the second" do
    row = session()
    history = tick(%{}, "⠋ Example", "1")
    row = AgentSessions.get(row.id)

    row
    |> Ecto.Changeset.change(
      report_state: "working",
      report_seq: 7,
      report_at: DateTime.add(@now, 1)
    )
    |> Repo.update!()

    history = tick(history, "⠋ Example", "1", now: DateTime.add(@now, 2))
    assert AgentSessions.get(row.id).status_signal == "report"
    history = tick(history, "✳ Example", "2", now: DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).state == "working"
    assert AgentSessions.get(row.id).status_signal == "report"
    _history = tick(history, "✳ Example", "2", now: DateTime.add(@now, 6))
    assert AgentSessions.get(row.id).state == "idle"
    assert AgentSessions.get(row.id).status_signal == "screen"
  end

  test "unchanged screen rereads do not make a newer agent report stale" do
    row = session()
    screen = File.read!("test/fixtures/session_status/working_spinner.txt")
    history = tick(%{}, "⠋ Example", "1", screen: screen)
    {:ok, row, _} = AgentSessions.fire(AgentSessions.get(row.id), :quiet)

    row
    |> Ecto.Changeset.change(
      report_state: "idle",
      report_seq: 1,
      report_at: DateTime.add(@now, 1),
      status_signal: "report"
    )
    |> Repo.update!()

    Enum.reduce([3, 6, 9], history, fn seconds, history ->
      history = tick(history, "⠋ Example", "1", screen: screen, now: DateTime.add(@now, seconds))
      assert AgentSessions.get(row.id).state == "idle"
      assert AgentSessions.get(row.id).status_signal == "report"
      history
    end)
  end

  test "board sessions share one window listing and use screen status" do
    for n <- 1..2 do
      id = Ecto.UUID.generate()

      session("board#{n}", %{
        id: id,
        kind: "epic_coordinator",
        tmux_server: "board",
        pane_id: "%#{n}",
        project: "work",
        ticket: "board#{n}"
      })

      Repo.insert!(%Foreman.PlanningSession{
        session_id: id,
        agent_session_id: id,
        project: "work",
        ticket: "board#{n}",
        window: "@#{n}",
        workdir: "/tmp",
        state: :running,
        launched_at: @now,
        last_activity_at: @now
      })
    end

    rows = Repo.all(Foreman.PlanningSession)
    parent = self()
    handler = "capture-transaction-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ ->
        if String.starts_with?(meta.query, "INSERT INTO \"session_captures\"") do
          send(parent, {:capture_transaction, Repo.in_transaction?()})
        end
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    runner = fn _, args, _ ->
      send(parent, {:tmux, args})

      cond do
        "list-panes" in args ->
          {"", 0}

        "list-windows" in args ->
          {Enum.map_join(rows, "\n", fn row ->
             "work\t#{row.ticket}\t#{row.window}\trunning\t0\t#{row.session_id}\t1\t✳ Example\tclaude\t%#{String.last(row.window)}"
           end), 0}

        "capture-pane" in args ->
          {File.read!("test/fixtures/session_status/idle_after_turn.txt"), 0}

        "display-message" in args ->
          {"1", 0}
      end
    end

    history = Foreman.Sessions.reconcile(%{}, runner: runner, now: @now)
    _history = Foreman.Sessions.reconcile(history, runner: runner, now: @now)
    for row <- rows, do: assert(AgentSessions.get(row.session_id).state == "idle")
    calls = calls()
    assert Enum.count(calls, &("list-windows" in &1)) == 2
    assert Enum.count(calls, &("list-panes" in &1)) == 2
    assert Enum.count(calls, &("capture-pane" in &1)) == 4
    assert Enum.count(calls, &("display-message" in &1)) == 4
    assert length(calls) == 12
    assert_receive {:capture_transaction, false}
    assert_receive {:capture_transaction, false}
    refute_received {:capture_transaction, true}
  end

  defp count_received(message, count \\ 0) do
    receive do
      ^message -> count_received(message, count + 1)
    after
      0 -> count
    end
  end

  defp calls(acc \\ []) do
    receive do
      {:tmux, args} -> calls([args | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  test "tmux failure leaves an existing external waiting card and its session unchanged" do
    row = session()
    {:ok, row, _} = AgentSessions.fire(row, :permission_prompt)

    card =
      Repo.insert!(%Foreman.Requests.Request{
        repo_key: "work",
        bead_id: "ticket",
        kind: "session_waiting",
        actor: "claude",
        session: row.name,
        agent_session_id: row.id,
        state: "pending",
        facts: %{"target" => "external", "window" => "any", "reason" => "permission"}
      })

    assert %{} = Foreman.Sessions.reconcile(%{}, runner: fn _, _, _ -> {"unavailable", 1} end)
    assert AgentSessions.get(row.id) == row
    assert Repo.get!(Foreman.Requests.Request, card.id).state == "pending"
  end

  test "a malformed board listing is an unreadable pane, not a missing pane" do
    assert {:error, :tmux_unavailable} =
             SessionTmux.observe(
               %{project: "work", ticket: "claude", window: "@1", session_id: "id"},
               runner: fn _, _, _ -> {"malformed\n", 0} end
             )
  end

  test "an unreadable external card target is not treated as a missing window" do
    assert {:error, :tmux_unavailable} =
             SessionTmux.external_target("any", runner: fn _, _, _ -> {"unavailable", 1} end)
  end

  test "both listings carry pane title and current command" do
    parent = self()

    runner = fn _, args, _ ->
      send(parent, {:listing, args})

      if "list-panes" in args do
        {"%1\t@1\twork\tclaude\t1\t\t\t123\t1\t0\t0,0\t✳ Example\tclaude\n", 0}
      else
        {"work\tclaude\t@1\trunning\t0\tid\t123\t✳ Example\tclaude\t%1\n", 0}
      end
    end

    assert {:ok, [pane]} = SessionTargets.list(runner: runner)
    assert pane.title == "✳ Example"
    assert pane.command == "claude"

    assert {:ok, seen} =
             SessionTmux.observe(
               %{project: "work", ticket: "claude", window: "@1", session_id: "id"},
               runner: runner
             )

    assert seen.title == "✳ Example"
    assert seen.command == "claude"
    assert seen.pane == "%1"

    for _ <- 1..2 do
      assert_receive {:listing, args}
      assert List.last(args) =~ "\#{pane_title}"
      assert List.last(args) =~ "\#{pane_current_command}"
    end
  end
end
