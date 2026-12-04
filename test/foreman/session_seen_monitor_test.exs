defmodule Foreman.SessionSeenMonitorTest do
  use Foreman.DataCase, async: false
  alias Foreman.{AgentSessions, Sessions}
  @now ~U[2026-12-03 20:00:00.000000Z]

  test "both servers mark only the pane in front on the second tick" do
    rows =
      for server <- ["default", "board"], pane <- ["%1", "%2"] do
        {:ok, row} =
          AgentSessions.create(%{
            name: "#{server}-#{pane}",
            kind: "build",
            harness: "pi",
            tmux_server: server,
            pane_id: pane
          })

        row
      end

    runner = runner()
    history = Sessions.reconcile(%{}, runner: runner, now: @now)
    assert Enum.all?(rows, &is_nil(AgentSessions.get(&1.id).seen_at))
    Sessions.reconcile(history, runner: runner, now: DateTime.add(@now, 3))

    for row <- rows do
      assert AgentSessions.get(row.id).seen_at ==
               if(row.pane_id == "%1", do: DateTime.add(@now, 3))
    end

    calls = calls()

    for socket <- ["default", "foreman"] do
      assert Enum.count(calls, &("list-clients" in &1 and socket in &1)) == 2
    end
  end

  test "a client read error leaves all seen times unchanged and breaks confirmation" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "error",
        kind: "build",
        harness: "pi",
        tmux_server: "default",
        pane_id: "%1"
      })

    normal = runner()
    history = Sessions.reconcile(%{}, runner: normal, now: @now)

    failed = fn cmd, args, opts ->
      if "list-clients" in args and "foreman" in args,
        do: {"unavailable", 1},
        else: normal.(cmd, args, opts)
    end

    history = Sessions.reconcile(history, runner: failed, now: DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).seen_at == nil
    history = Sessions.reconcile(history, runner: normal, now: DateTime.add(@now, 6))
    assert AgentSessions.get(row.id).seen_at == nil
    Sessions.reconcile(history, runner: normal, now: DateTime.add(@now, 9))
    assert AgentSessions.get(row.id).seen_at == DateTime.add(@now, 9)
  end

  test "a pane listing error cannot mark a session seen" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "listing-error",
        kind: "build",
        harness: "pi",
        tmux_server: "default",
        pane_id: "%1"
      })

    normal = runner()
    history = Sessions.reconcile(%{}, runner: normal, now: @now)

    failed = fn cmd, args, opts ->
      if "list-panes" in args, do: {"unavailable", 1}, else: normal.(cmd, args, opts)
    end

    Sessions.reconcile(history, runner: failed, now: DateTime.add(@now, 3))
    assert AgentSessions.get(row.id).seen_at == nil
  end

  test "a pane kept in front writes only once until its lifecycle changes" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "steady",
        kind: "build",
        harness: "pi",
        tmux_server: "board",
        pane_id: "%1"
      })

    row |> Ecto.Changeset.change(state_at: @now) |> Repo.update!()
    normal = runner()

    history =
      Enum.reduce(0..10, %{}, fn tick, history ->
        Sessions.reconcile(history, runner: normal, now: DateTime.add(@now, tick * 3))
      end)

    assert AgentSessions.get(row.id).seen_at == DateTime.add(@now, 3)
    AgentSessions.fire(row, :output_changed, at: DateTime.add(@now, 31))
    Sessions.reconcile(history, runner: normal, now: DateTime.add(@now, 33))
    assert AgentSessions.get(row.id).seen_at == DateTime.add(@now, 33)
  end

  defp runner do
    parent = self()

    fn _, args, _ ->
      send(parent, {:tmux, args})

      cond do
        "list-clients" in args ->
          {"tty1\t%1\tattached,focused,UTF-8\t1\t1796328000\n", 0}

        "list-panes" in args ->
          {"%1\t@1\twork\tfirst\t1\t\t\t1\t1\t0\t0,0\tExample\tpi\n%2\t@2\twork\tsecond\t1\t\t\t1\t1\t0\t0,0\tExample\tpi\n",
           0}

        true ->
          {"", 0}
      end
    end
  end

  defp calls(acc \\ []) do
    receive do
      {:tmux, args} -> calls([args | acc])
    after
      0 -> acc
    end
  end
end
