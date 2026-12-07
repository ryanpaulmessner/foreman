defmodule Foreman.SessionFinishMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "session_finish_migration"
  @version 20_261_203_210_242
  Code.require_file("priv/repo/migrations/20261203210242_add_finished_at_to_agent_sessions.exs")
  @migration Foreman.Repo.Migrations.AddFinishedAtToAgentSessions
  Code.require_file("priv/repo/migrations/20261203213552_add_finish_phase_to_agent_sessions.exs")
  @phase Foreman.Repo.Migrations.AddFinishPhaseToAgentSessions

  test "finished_at is nullable with no backfill and rolls back without changing old rows" do
    Repo.query!("CREATE SCHEMA #{@prefix}")
    Repo.query!("CREATE TABLE #{@prefix}.agent_sessions (id integer PRIMARY KEY, state text)")
    Repo.query!("INSERT INTO #{@prefix}.agent_sessions VALUES (1, 'idle')")
    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)
    assert [[1, "idle", nil]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows

    assert [["timestamp without time zone", "YES"]] =
             Repo.query!(
               "SELECT data_type, is_nullable FROM information_schema.columns WHERE table_schema = '#{@prefix}' AND column_name = 'finished_at'"
             ).rows

    assert :ok = Ecto.Migrator.up(Repo, @version + 1, @phase, opts)
    assert [[1, "idle", nil, nil]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows
    assert :ok = Ecto.Migrator.down(Repo, @version + 1, @phase, opts)
    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)
    assert [[1, "idle"]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows
  end
end
