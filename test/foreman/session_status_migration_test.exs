defmodule Foreman.SessionStatusMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "session_status_migration"
  @version 20_261_203_170_224
  Code.require_file(
    "priv/repo/migrations/20261203170224_add_status_evidence_to_agent_sessions.exs"
  )

  @migration Foreman.Repo.Migrations.AddStatusEvidenceToAgentSessions

  test "five nullable evidence columns round trip without changing existing rows" do
    Repo.query!("CREATE SCHEMA #{@prefix}")
    Repo.query!("CREATE TABLE #{@prefix}.agent_sessions (id integer PRIMARY KEY, state text)")
    Repo.query!("INSERT INTO #{@prefix}.agent_sessions VALUES (1, 'working')")
    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)

    assert Repo.query!(
             "SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_schema = '#{@prefix}' AND table_name = 'agent_sessions' AND column_name NOT IN ('id', 'state') ORDER BY column_name"
           ).rows == [
             ["report_at", "timestamp without time zone", "YES"],
             ["report_seq", "bigint", "YES"],
             ["report_state", "text", "YES"],
             ["status_rule", "text", "YES"],
             ["status_signal", "text", "YES"]
           ]

    assert [[1, "working", nil, nil, nil, nil, nil]] =
             Repo.query!(
               "SELECT id, state, report_state, report_seq, report_at, status_signal, status_rule FROM #{@prefix}.agent_sessions"
             ).rows

    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)
    assert [[1, "working"]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows
  end
end
