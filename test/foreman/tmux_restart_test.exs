defmodule Foreman.TmuxRestartTest do
  @moduledoc "Restart detection in the monitor tick (spec decision 2), with a fake tmux runner."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, PlanningSession, RestartBatches, TmuxServers}

  # Server start times in the recent past: the old server, then the new one.
  setup do
    now = System.os_time(:second)
    Process.put(:old, now - 7200)
    Process.put(:new, now - 600)
    :ok
  end

  defp old, do: Process.get(:old)
  defp new, do: Process.get(:new)

  # One external pane line (7 identity fields, 7 activity fields, the server start time).
  defp pane(id, started \\ nil),
    do: "#{id}\t@1\twork\tw#{id}\t1\t\t\t100\t1\t0\t0,0\ttitle\tpi\t1234\t#{started || old()}\n"

  defp runner(external, opts \\ []) do
    parent = self()
    board = Keyword.get(opts, :board, {"", 0})

    fn "tmux", args, _ ->
      send(parent, {:tmux, args})

      cond do
        "list-panes" in args -> external
        "list-windows" in args -> board
        true -> {"", 0}
      end
    end
  end

  defp tick(external, opts \\ []),
    do: Foreman.Sessions.reconcile(%{}, runner: runner(external, opts))

  defp live(name, pane, attrs \\ %{}) do
    started = Map.get(attrs, :started_at, DateTime.from_unix!(old() + 60))

    agent_session(
      Map.merge(
        %{
          name: name,
          pane_id: pane,
          harness: "claude",
          conversation_id: "conv-#{name}",
          started_at: started,
          last_seen_at: started
        },
        attrs
      )
    )
  end

  defp reload(row), do: AgentSessions.get(row.id)

  defp batches, do: Repo.all(Foreman.RestartBatchRecord)

  test "the first listing stores the server start time and ends nothing" do
    a = live("a", "%1")
    tick({pane("%1"), 0})

    assert TmuxServers.started_at("default") == DateTime.from_unix!(old())
    assert is_nil(reload(a).ended_at)
    assert batches() == []
  end

  test "a new server start time ends every live row on that socket with reason restart" do
    a = live("a", "%1")
    b = live("b", "%2")
    {:ok, _, _} = AgentSessions.fire(b, :output_changed)
    tick({pane("%1") <> pane("%2"), 0})

    # The new server numbers its panes from zero: %1 is listed again, but it is another pane.
    tick({pane("%1", new()), 0})

    for row <- [a, b] do
      ended = reload(row)
      assert ended.state == "ended"
      assert ended.end_reason == "restart"
    end

    assert reload(b).ended_from == "working"
    assert TmuxServers.started_at("default") == DateTime.from_unix!(new())

    assert [%{state: "offered", tmux_socket: "default"} = batch] = batches()

    assert batch |> RestartBatches.rows() |> Enum.map(& &1.session.id) |> Enum.sort() ==
             Enum.sort([a.id, b.id])
  end

  test "a row claimed after the new server started is not ended" do
    a = live("a", "%1")
    tick({pane("%1"), 0})
    fresh = live("fresh", "%2", %{started_at: DateTime.from_unix!(new() + 5)})
    tick({pane("%2", new()), 0})

    assert reload(a).end_reason == "restart"
    assert is_nil(reload(fresh).ended_at)
    assert [batch] = batches()
    assert [%{session: %{id: id}}] = RestartBatches.rows(batch)
    assert id == a.id
  end

  test "no server and two or more live sessions is a restart with one batch" do
    a = live("a", "%1")
    b = live("b", "%2")
    tick({"no server running on /private/tmp/tmux-501/default\n", 1})

    assert reload(a).end_reason == "restart"
    assert reload(b).end_reason == "restart"
    assert [%{state: "offered"} = batch] = batches()
    assert length(RestartBatches.rows(batch)) == 2
  end

  test "no server and one live session is pane gone without a batch" do
    a = live("a", "%1")
    tick({"error connecting to /private/tmp/tmux-501/default (No such file or directory)\n", 1})

    assert reload(a).end_reason == "pane_gone"
    assert batches() == []
  end

  test "a single pane gone while its server lives is pane gone without a batch" do
    a = live("a", "%1")
    b = live("b", "%2")
    tick({pane("%1") <> pane("%2"), 0})
    tick({pane("%2"), 0})

    assert reload(a).end_reason == "pane_gone"
    assert is_nil(reload(b).ended_at)
    assert batches() == []
  end

  test "a tmux error ends nothing and makes no batch" do
    a = live("a", "%1")
    b = live("b", "%2")
    tick({pane("%1") <> pane("%2"), 0})
    tick({"open terminal failed: permission denied\n", 1})
    tick({"garbled\n", 0})

    assert is_nil(reload(a).ended_at)
    assert is_nil(reload(b).ended_at)
    assert batches() == []
    assert TmuxServers.started_at("default") == DateTime.from_unix!(old())
  end

  test "a second restart while a batch is offered adds its sessions to that batch" do
    a = live("a", "%1")
    b = live("b", "%2")
    tick({"no server running on default\n", 1})
    assert [batch] = batches()

    c = live("c", "%3", %{started_at: DateTime.from_unix!(new() + 10)})
    d = live("d", "%4", %{started_at: DateTime.from_unix!(new() + 10)})
    tick({"no server running on default\n", 1})

    assert [same] = batches()
    assert same.id == batch.id

    assert same |> RestartBatches.rows() |> Enum.map(& &1.session.id) |> Enum.sort() ==
             Enum.sort([a.id, b.id, c.id, d.id])
  end

  test "detection adds no tmux command to the tick" do
    live("a", "%1")
    live("b", "%2")
    kinds = fn -> commands() |> Enum.map(&Enum.at(&1, 3)) |> Enum.frequencies() end
    tick({pane("%1") <> pane("%2"), 0})
    plain = kinds.()
    tick({pane("%1", new()), 0})

    # A plain tick: one pane listing, one client listing per socket, one first-screen
    # capture per pane. The restart tick shares the pane listing and captures nothing
    # for the rows it ended.
    assert plain == %{"list-panes" => 1, "list-clients" => 2, "capture-pane" => 2}
    assert kinds.() == %{"list-panes" => 1, "list-clients" => 2}
  end

  test "a row claimed while the listing runs is not ended" do
    a = live("a", "%1")
    parent = self()

    runner = fn "tmux", args, _ ->
      if "list-panes" in args do
        # A registration that commits while tmux is being read.
        send(parent, {:claimed, live("late", "%5", %{started_at: DateTime.utc_now()})})
        {"no server running on default\n", 1}
      else
        {"", 0}
      end
    end

    Foreman.Sessions.reconcile(%{}, runner: runner)
    assert_received {:claimed, late}

    assert reload(a).end_reason == "pane_gone"
    assert is_nil(reload(late).ended_at)
    assert batches() == []
  end

  test "a restart tick does not observe or capture the panes of the rows it ended" do
    live("a", "%1")
    live("b", "%2")
    tick({pane("%1") <> pane("%2"), 0})
    flush()
    tick({pane("%1", new()) <> pane("%2", new()), 0})
    refute Enum.any?(commands(), &("capture-pane" in &1))
  end

  test "a row ended by a restart is not marked seen or Done in that tick" do
    a = live("a", "%1")
    b = live("b", "%2")
    {:ok, _, _} = AgentSessions.fire(a, :output_changed)

    runner = fn started ->
      fn "tmux", args, _ ->
        cond do
          "list-clients" in args -> {"tty1\t%1\tattached,focused,UTF-8\t1\t1796328000\n", 0}
          "list-panes" in args -> {pane("%1", started) <> pane("%2", started), 0}
          true -> {"", 0}
        end
      end
    end

    history = Foreman.Sessions.reconcile(%{}, runner: runner.(old()))
    Foreman.Sessions.reconcile(history, runner: runner.(new()))

    for row <- [a, b] do
      ended = reload(row)
      assert ended.end_reason == "restart"
      assert is_nil(ended.seen_at)
      assert is_nil(ended.finished_at)
    end
  end

  describe "board socket" do
    setup do
      planning =
        Repo.insert!(%PlanningSession{
          project: "sample",
          ticket: "s-1",
          window: "@4",
          workdir: "/tmp",
          state: :running,
          launched_at: DateTime.from_unix!((old() + 60) * 1_000_000, :microsecond)
        })

      row = AgentSessions.sync_planning(planning)

      row =
        row
        |> Ecto.Changeset.change(
          started_at: DateTime.from_unix!((old() + 60) * 1_000_000, :microsecond),
          last_seen_at: nil
        )
        |> Repo.update!()

      %{planning: planning, row: row}
    end

    defp window(planning, started),
      do:
        {"sample\ts-1\t@4\trunning\t0\t#{planning.session_id}\t100\ttitle\tclaude\t%4\t#{started}\n",
         0}

    test "a board launch that started the new server is not ended", c do
      tick({"", 0}, board: window(c.planning, old()))
      tick({"", 0}, board: window(c.planning, new()))

      assert is_nil(reload(c.row).ended_at)
      assert batches() == []
    end

    test "a board session not yet in tmux does not count toward a restart", c do
      Repo.update_all(PlanningSession, set: [window: nil, state: :starting])
      other = live("other", "%9", %{tmux_server: "board", kind: "build"})
      tick({"", 0}, board: {"no server running on foreman\n", 1})

      assert is_nil(reload(c.row).ended_at)
      refute reload(other).end_reason == "restart"
      assert batches() == []
    end

    test "a new board server ends the board row with reason restart", c do
      tick({"", 0}, board: window(c.planning, old()))
      assert TmuxServers.started_at("foreman") == DateTime.from_unix!(old())
      assert is_nil(reload(c.row).ended_at)

      tick({"", 0}, board: {"other\tx\t@0\trunning\t0\tother\t1\tt\tsh\t%0\t#{new()}\n", 0})

      assert reload(c.row).end_reason == "restart"
      assert [%{tmux_socket: "foreman"} = batch] = batches()
      assert [%{session: %{id: id}}] = RestartBatches.rows(batch)
      assert id == c.row.id
    end
  end

  defp flush do
    receive do
      {:tmux, _} -> flush()
    after
      0 -> :ok
    end
  end

  defp commands(acc \\ []) do
    receive do
      {:tmux, args} -> commands([args | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end
end
