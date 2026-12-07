defmodule Foreman.MessageQueueMigrationTest do
  use Foreman.DataCase, async: false
  @prefix "message_queue_migration"
  @version 20_261_203_191_206
  Code.require_file("priv/repo/migrations/20261203191206_extend_message_queue.exs")
  @migration Foreman.Repo.Migrations.ExtendMessageQueue

  test "old states and card index round trip without losing rows" do
    Repo.query!("CREATE SCHEMA #{@prefix}")
    Repo.query!("CREATE TABLE #{@prefix}.agent_sessions (id uuid PRIMARY KEY)")

    Repo.query!("""
    CREATE TABLE #{@prefix}.queued_notes (
      id bigserial PRIMARY KEY, coordinator_id uuid, subject_id uuid, request_id uuid,
      kind text NOT NULL, state text NOT NULL,
      CONSTRAINT queued_notes_kind CHECK (kind IN ('answer', 'relaunch')),
      CONSTRAINT queued_notes_state CHECK (state IN ('queued', 'sending', 'sent', 'failed', 'withdrawn'))
    )
    """)

    Repo.query!(
      "CREATE UNIQUE INDEX queued_notes_request_id_index ON #{@prefix}.queued_notes (request_id) WHERE request_id IS NOT NULL"
    )

    Repo.query!(
      "CREATE INDEX queued_notes_coordinator_id_index ON #{@prefix}.queued_notes (coordinator_id) WHERE state IN ('queued', 'sending')"
    )

    Repo.query!(
      "CREATE UNIQUE INDEX queued_notes_open_relaunch_index ON #{@prefix}.queued_notes (subject_id) WHERE kind = 'relaunch' AND state IN ('queued', 'sending')"
    )

    Repo.query!(
      "INSERT INTO #{@prefix}.queued_notes (kind, state) SELECT 'answer', unnest(ARRAY['queued','sending','sent','failed','withdrawn'])"
    )

    opts = [prefix: @prefix, log: false, migration_lock: false]
    assert :ok = Ecto.Migrator.up(Repo, @version, @migration, opts)

    assert Repo.query!("SELECT state FROM #{@prefix}.queued_notes ORDER BY id").rows ==
             [["waiting"], ["typing"], ["sent_started"], ["failed_while_typing"], ["cancelled"]]

    assert Repo.query!("SELECT sender_id, hold_until, entered_at FROM #{@prefix}.queued_notes").rows ==
             List.duplicate([nil, nil, nil], 5)

    assert :ok = Ecto.Migrator.down(Repo, @version, @migration, opts)

    assert Repo.query!("SELECT state FROM #{@prefix}.queued_notes ORDER BY id").rows ==
             [["queued"], ["sending"], ["sent"], ["failed"], ["withdrawn"]]
  end
end
