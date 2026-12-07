defmodule Foreman.SessionSeenStoreTest do
  use Foreman.DataCase, async: false
  alias Foreman.AgentSessions

  test "seen writes take the name lock before the row lock and leave lifecycle fields alone" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "seen-lock",
        kind: "build",
        tmux_server: "default",
        pane_id: "%1"
      })

    parent = self()
    handler = "seen-lock-#{System.unique_integer()}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, _ -> send(parent, {:query, meta.query}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)
    at = DateTime.add(row.state_at, 1)
    assert {:ok, updated} = AgentSessions.mark_seen(row.id, now: at)

    assert Map.delete(Map.from_struct(updated), :seen_at) ==
             Map.delete(Map.from_struct(row), :seen_at)

    assert updated.seen_at == at
    queries = queries()
    advisory = Enum.find_index(queries, &String.contains?(&1, "pg_advisory_xact_lock"))
    row_lock = Enum.find_index(queries, &String.contains?(&1, "FOR UPDATE"))
    write = Enum.find_index(queries, &String.starts_with?(&1, "UPDATE"))
    assert is_integer(advisory) and advisory < row_lock and row_lock < write
    assert {:ok, ^updated} = AgentSessions.mark_seen(row.id, now: DateTime.add(at, 5))
    refute Enum.any?(queries(), &String.starts_with?(&1, "UPDATE"))
  end

  test "a newer finish can be seen even when the idle state time is older than the last look" do
    {:ok, row} = AgentSessions.create(%{name: "seen-finish", kind: "build"})
    at = row.state_at

    row =
      row
      |> Ecto.Changeset.change(
        state: "idle",
        seen_at: DateTime.add(at, 1),
        finished_at: DateTime.add(at, 2)
      )
      |> Repo.update!()

    assert {:ok, updated} = AgentSessions.mark_seen(row.id, now: DateTime.add(at, 3))
    assert updated.seen_at == DateTime.add(at, 3)
    assert updated.finished_at == row.finished_at
    assert {:ok, ^updated} = AgentSessions.mark_seen(row.id, now: DateTime.add(at, 4))
  end

  test "mark not seen on an idle session restores its finish and can be cleared again" do
    {:ok, row} = AgentSessions.create(%{name: "manual-done", kind: "build"})

    row =
      row
      |> Ecto.Changeset.change(state: "idle", seen_at: DateTime.add(row.state_at, 1))
      |> Repo.update!()

    assert {:ok, unseen} = AgentSessions.mark_not_seen(row.id)
    assert unseen.seen_at == nil
    assert unseen.finished_at == row.state_at
    assert {:ok, seen} = AgentSessions.mark_seen(row.id, now: DateTime.add(row.state_at, 2))
    assert seen.seen_at == DateTime.add(row.state_at, 2)
    assert {:ok, again} = AgentSessions.mark_not_seen(row.id)
    assert again.finished_at == unseen.finished_at
    AgentSessions.fire(row, :output_changed)
    assert {:error, :invalid} = AgentSessions.mark_not_seen(row.id)
  end

  test "an observation cannot mark a replacement pane" do
    {:ok, row} =
      AgentSessions.create(%{
        name: "seen-replaced",
        kind: "build",
        tmux_server: "default",
        pane_id: "%1"
      })

    AgentSessions.opened_pane(row, "%2")
    assert {:ok, updated} = AgentSessions.mark_seen(row.id, observed: row)
    assert updated.seen_at == nil
  end

  defp queries(acc \\ []) do
    receive do
      {:query, query} -> queries([query | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end
end
