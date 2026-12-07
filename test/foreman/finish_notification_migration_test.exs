defmodule Foreman.FinishNotificationMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "finish_notification_migration"
  @version 20_261_204_203_037
  Code.require_file("priv/repo/migrations/20261204203037_create_session_finish_notifications.exs")
  @migration Foreman.Repo.Migrations.CreateSessionFinishNotifications

  test "the table is new, keeps one row per session and finish, and rolls back" do
    Repo.query!("CREATE SCHEMA #{@prefix}")
    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)
    id = Ecto.UUID.dump!(Ecto.UUID.generate())

    insert = fn state ->
      Repo.query(
        "INSERT INTO #{@prefix}.session_finish_notifications (session_id, finished_at, state, title, body, decided_at) VALUES ($1, '2026-12-03 20:00:00', $2, 't', 'b', now())",
        [id, state]
      )
    end

    assert {:ok, _} = insert.("notified")
    assert {:error, %Postgrex.Error{postgres: %{code: :unique_violation}}} = insert.("skipped")
    Repo.query!("DELETE FROM #{@prefix}.session_finish_notifications")
    assert {:error, %Postgrex.Error{postgres: %{code: :check_violation}}} = insert.("waiting")
    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)

    assert [[0]] =
             Repo.query!(
               "SELECT count(*) FROM information_schema.tables WHERE table_schema = '#{@prefix}' AND table_name = 'session_finish_notifications'"
             ).rows
  end
end
