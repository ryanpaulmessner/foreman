defmodule Foreman.RestartResumePropertyTest do
  @moduledoc """
  The rules to keep (fm-eww.4, spec decision 6), over random runs of the real runner and
  the stored batch: presses, checks, ticks, a fake clock, sessions that come up, start
  results (ok, failed, tmux error, a start cut off), Resume by hand, board restarts and
  tmux restarts. After every step: nothing started before the press; an unchecked row
  never started; a row started at most one time; at most one row was starting; a
  coordinator started before the builds of its batch.
  """
  use Foreman.DataCase, async: false
  use ExUnitProperties
  import Foreman.AgentSessionFixtures
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, RestartBatchRecord, RestartBatches, RestartResume}
  alias Foreman.RestartBatchRowRecord, as: Row

  @t0 ~U[2026-12-04 12:00:00.000000Z]
  @kinds [main: "main_coordinator", epic: "epic_coordinator", b1: "build", b2: "build"]
  @rank %{"main_coordinator" => 0, "epic_coordinator" => 1, "build" => 2}

  defp command do
    index = integer(0..3)

    frequency([
      {1, constant(:press)},
      {2, map(index, &{:toggle, &1})},
      {8, constant(:tick)},
      {6, constant(:drive)},
      {5, map(member_of([500, 2_000, 5_000, 30_000, 61_000]), &{:advance, &1})},
      {5, map(index, &{:working, &1})},
      {1, map(index, &{:by_hand, &1})},
      {1, constant(:board_restart)},
      {1, constant(:tmux_restart)}
    ])
  end

  defp outcome, do: member_of([:ok, :ok, :ok, :fail, :tmux, :hang])

  property "the rules hold over random runs" do
    check all(
            press <- member_of([[], [:press]]),
            commands <- list_of(command(), max_length: 60),
            outcomes <- list_of(outcome(), length: 4),
            max_runs: 60,
            max_shrinking_steps: 0
          ) do
      run(press ++ commands, outcomes)
    end
  end

  defp run(commands, outcomes) do
    tag = System.unique_integer([:positive])

    sessions =
      @kinds
      |> Enum.map(fn {key, kind} ->
        agent_session(
          name: "#{key}-#{tag}",
          kind: kind,
          harness: "claude",
          conversation_id: "conv-#{key}-#{tag}"
        )
      end)

    [_main, epic, b1, _b2] = sessions
    Repo.update_all(from(s in AgentSession, where: s.id == ^b1.id), set: [parent_id: epic.id])
    results = Map.new(Enum.zip(Enum.map(sessions, & &1.id), outcomes))
    {:ok, log} = Agent.start_link(fn -> %{launches: [], errors: []} end)
    {:ok, clock} = Agent.start_link(fn -> @t0 end)
    {:ok, _} = RestartBatches.restart(sessions, "default", @t0)

    ctx = %{
      sessions: sessions,
      results: results,
      log: log,
      clock: clock,
      runner: nil,
      tag: tag,
      n: 0
    }

    ctx = start_runner(ctx)

    ctx =
      Enum.reduce(commands, ctx, fn command, ctx ->
        ctx = step(command, ctx)
        check_rules(ctx)
        ctx
      end)

    l = Agent.get(ctx.log, & &1)

    if System.get_env("PROP_STATS"),
      do:
        IO.puts(
          "RUN launches=#{length(l.launches)} results=#{inspect(Repo.all(from r in Row, join: s in AgentSession, on: s.id == r.session_id, where: like(s.name, ^"%-#{ctx.tag}"), select: r.result))}"
        )

    stop_runner(ctx)
    # Close this run's batch so the next run can open one.
    Repo.update_all(
      from(b in RestartBatchRecord, where: b.state in ["offered", "resuming", "done"]),
      set: [state: "dismissed"]
    )
  end

  defp start_runner(ctx) do
    log = ctx.log
    results = ctx.results
    clock = ctx.clock
    name = :"rr_prop_#{ctx.tag}_#{ctx.n}"

    launcher = fn %AgentSession{} = session ->
      record_launch(log, session)

      case Map.fetch!(results, session.id) do
        :ok ->
          Repo.update_all(from(s in AgentSession, where: s.id == ^session.id),
            set: [ended_at: nil, state: "starting", state_at: DateTime.utc_now()]
          )

          {:ok, session}

        :fail ->
          {:error, :workdir_gone}

        :tmux ->
          {:error, :tmux_unavailable}

        :hang ->
          Process.sleep(:infinity)
      end
    end

    start_supervised!(
      {RestartResume,
       name: name, now: fn -> Agent.get(clock, & &1) end, launcher: launcher, tick: nil},
      id: name
    )

    # The runner's first tick (a board start) runs before the next step.
    settle(%{ctx | runner: name, n: ctx.n + 1}, 200)
  end

  defp stop_runner(ctx), do: stop_supervised!(ctx.runner)

  # At launch time the row must be starting in a resuming batch, checked, and not
  # launched before from that batch.
  defp record_launch(log, session) do
    row =
      Repo.one(
        from r in Row,
          join: b in RestartBatchRecord,
          on: b.id == r.batch_id,
          where: r.session_id == ^session.id and b.state == "resuming",
          select: {b.id, r.checked, r.result}
      )

    Agent.update(log, fn l ->
      errors =
        case row do
          {_, true, "starting"} -> l.errors
          other -> [{:launch_outside_rules, session.name, other} | l.errors]
        end

      key = row && elem(row, 0)

      errors =
        if Enum.any?(l.launches, &(&1 == {key, session.id})),
          do: [{:twice, session.name} | errors],
          else: errors

      %{l | launches: l.launches ++ [{key, session.id}], errors: errors}
    end)
  end

  defp tick(ctx) do
    send(Process.whereis(ctx.runner), :tick)
    settle(ctx, 200)
  end

  defp settle(ctx, 0), do: ctx

  defp settle(ctx, n) do
    state = :sys.get_state(ctx.runner)

    busy =
      Enum.any?(state.starts, fn {{_, id}, v} ->
        v == :running and Map.get(ctx.results, id) != :hang
      end)

    if busy do
      Process.sleep(2)
      settle(ctx, n - 1)
    else
      ctx
    end
  end

  defp open_batch do
    Repo.one(from b in RestartBatchRecord, where: b.state in ["offered", "resuming", "done"])
  end

  defp step(:press, ctx) do
    if batch = open_batch(), do: RestartBatches.resume(batch.id)
    ctx
  end

  defp step({:toggle, i}, ctx) do
    with %{id: id} <- open_batch(),
         session = Enum.at(ctx.sessions, i),
         %Row{checked: checked} <-
           Repo.one(from r in Row, where: r.batch_id == ^id and r.session_id == ^session.id) do
      RestartBatches.check(id, session.id, !checked)
    end

    ctx
  end

  defp step(:tick, ctx), do: tick(ctx)

  # 2.5 s pass, every session that came up leaves "starting", and the runner looks.
  defp step(:drive, ctx) do
    ctx = step({:advance, 2_500}, ctx)
    ctx = Enum.reduce(0..3, ctx, &step({:working, &1}, &2))
    tick(ctx)
  end

  defp step({:advance, ms}, ctx) do
    Agent.update(ctx.clock, &DateTime.add(&1, ms, :millisecond))
    ctx
  end

  defp step({:working, i}, ctx) do
    case AgentSessions.get(Enum.at(ctx.sessions, i).id) do
      %AgentSession{ended_at: nil, state: "starting"} = row ->
        AgentSessions.fire(row, :output_changed)

      _ ->
        :ok
    end

    ctx
  end

  defp step({:by_hand, i}, ctx) do
    row = AgentSessions.get(Enum.at(ctx.sessions, i).id)
    if row.ended_at, do: AgentSessions.fire(row, :resume, run: fn _, _ -> :ok end)
    ctx
  end

  defp step(:board_restart, ctx) do
    stop_runner(ctx)
    start_runner(ctx)
  end

  defp step(:tmux_restart, ctx) do
    live =
      ctx.sessions
      |> Enum.map(&AgentSessions.get(&1.id))
      |> Enum.filter(&is_nil(&1.ended_at))

    if live != [] do
      at = Agent.get(ctx.clock, & &1)
      Agent.update(ctx.clock, &DateTime.add(&1, 1, :millisecond))
      RestartBatches.restart(live, "default", DateTime.add(at, 1, :millisecond))
    end

    ctx
  end

  defp check_rules(ctx) do
    %{launches: launches, errors: errors} = Agent.get(ctx.log, & &1)
    assert errors == []

    # At most one row starting in any batch.
    starting =
      Repo.all(
        from r in Row,
          where: r.result == "starting",
          group_by: r.batch_id,
          select: count(r.session_id)
      )

    assert Enum.all?(starting, &(&1 <= 1))

    # An unchecked row never started; nothing started before a press.
    started =
      Repo.all(
        from r in Row,
          where: r.result in ["starting", "resumed", "unconfirmed"] or not is_nil(r.started_at),
          select: {r.batch_id, r.checked}
      )

    assert Enum.all?(started, fn {_, checked} -> checked end)

    # Per batch, launches follow the kind order: a coordinator before its builds.
    kinds = Map.new(ctx.sessions, &{&1.id, @rank[&1.kind]})

    for {_batch, group} <- Enum.group_by(launches, &elem(&1, 0)) do
      ranks = Enum.map(group, &kinds[elem(&1, 1)])
      assert ranks == Enum.sort(ranks)
    end
  end
end
