defmodule Foreman.SessionReportMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "session_report_migration"
  @version 20_261_203_191_545
  Code.require_file(
    "priv/repo/migrations/20261203191545_add_report_started_at_to_agent_sessions.exs"
  )

  @migration Foreman.Repo.Migrations.AddReportStartedAtToAgentSessions

  test "the nullable agent start time round trips without backfilling reports" do
    Repo.query!("CREATE SCHEMA #{@prefix}")

    Repo.query!(
      "CREATE TABLE #{@prefix}.agent_sessions (id integer PRIMARY KEY, report_seq bigint)"
    )

    Repo.query!("INSERT INTO #{@prefix}.agent_sessions VALUES (1, 42)")
    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)
    assert [[1, 42, nil]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows

    assert [["timestamp without time zone", "YES"]] =
             Repo.query!(
               "SELECT data_type, is_nullable FROM information_schema.columns WHERE table_schema = '#{@prefix}' AND column_name = 'report_started_at'"
             ).rows

    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)
    assert [[1, 42]] = Repo.query!("SELECT * FROM #{@prefix}.agent_sessions").rows
  end
end
