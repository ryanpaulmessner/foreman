defmodule Foreman.SessionPinsTest do
  use Foreman.DataCase, async: true
  import Foreman.AgentSessionFixtures
  alias Foreman.AgentSessions

  test "pins keep insertion order, not name order, and repeated pin keeps its place" do
    z = agent_session(name: "z")
    a = agent_session(name: "a")
    at = ~U[2026-12-04 10:00:00.000000Z]
    AgentSessions.pin(z.id, now: at)
    AgentSessions.pin(a.id, now: DateTime.add(at, 1))
    AgentSessions.pin(z.id, now: DateTime.add(at, 2))
    assert Enum.map(AgentSessions.pinned(now: at), & &1.id) == [z.id, a.id]
  end

  test "ended pin expires exactly seven days after end, including after a board read gap" do
    at = ~U[2026-12-04 10:00:00.000000Z]
    row = agent_session() |> AgentSessions.end_session(at)
    AgentSessions.pin(row.id, now: at)
    assert [%{id: id}] = AgentSessions.pinned(now: DateTime.add(at, 604_799))
    assert id == row.id
    assert AgentSessions.pinned(now: DateTime.add(at, 604_800)) == []
    assert AgentSessions.get(row.id).pinned_at == nil
  end

  test "resuming after the expiry deadline cannot revive an old pin" do
    at = ~U[2026-12-04 10:00:00.000000Z]
    row = agent_session(kind: "epic_coordinator")
    {:ok, parked, _} = AgentSessions.fire(row, :park, at: at)
    AgentSessions.pin(parked.id, now: at)

    assert {:ok, resumed, _} =
             AgentSessions.fire(parked, :resume,
               at: DateTime.add(at, 604_800),
               data: %{resumable: true}
             )

    assert resumed.pinned_at == nil
  end

  test "pin writes do not replace lifecycle or identity facts" do
    row = agent_session()
    {:ok, working, _} = AgentSessions.fire(row, :output_changed)
    {:ok, pinned} = AgentSessions.pin(row.id)
    assert pinned.state == working.state
    assert pinned.state_at == working.state_at
    assert pinned.name == row.name
    assert {:ok, ended, _} = AgentSessions.fire(row, :exited)
    assert ended.pinned_at == pinned.pinned_at
    assert {:ok, unpinned} = AgentSessions.unpin(row.id)
    assert unpinned.state == "ended"
    assert unpinned.ended_at == ended.ended_at
  end

  test "active pins have no age limit and missing identities return an error" do
    row = agent_session()
    at = ~U[2026-12-04 10:00:00.000000Z]
    AgentSessions.pin(row.id, now: at)
    assert [%{id: id}] = AgentSessions.pinned(now: DateTime.add(at, 86400 * 100))
    assert id == row.id
    assert {:error, :not_found} = AgentSessions.pin("bad id")
    assert {:error, :not_found} = AgentSessions.unpin(Ecto.UUID.generate())
  end

  test "pin is stored on the board and unpin removes it" do
    row = agent_session()
    at = ~U[2026-12-04 10:00:00.000000Z]
    assert {:ok, pinned} = AgentSessions.pin(row.id, now: at)
    assert Map.get(pinned, :pinned_at) == at
    assert Map.get(AgentSessions.get(row.id), :pinned_at) == at
    assert {:ok, unpinned} = AgentSessions.unpin(row.id)
    assert Map.get(unpinned, :pinned_at) == nil
    assert Map.get(AgentSessions.get(row.id), :pinned_at) == nil
  end
end
