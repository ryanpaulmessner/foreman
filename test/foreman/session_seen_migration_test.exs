defmodule Foreman.SessionSeenMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "session_seen_migration"
  @version 20_261_203_202_852
  Code.require_file("priv/repo/migrations/20261203202852_add_seen_at_to_agent_sessions.exs")
  @migration Foreman.Repo.Migrations.AddSeenAtToAgentSessions

  test "seen_at is nullable, needs no backfill, and rolls back without changing old rows" do
    Repo.query!("CREATE SCHEMA #{@prefix}")
    Repo.query!("CREATE TABLE #{@prefix}.agent_sessions (id integer PRIMARY KEY, state text)")
    Repo.query!("INSERT INTO #{@prefix}.agent_sessions VALUES (1, 'working')")
    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)
    assert [[1, "working", nil]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows

    assert [["timestamp without time zone", "YES"]] =
             Repo.query!(
               "SELECT data_type, is_nullable FROM information_schema.columns WHERE table_schema = '#{@prefix}' AND column_name = 'seen_at'"
             ).rows

    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)
    assert [[1, "working"]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows
  end
end
