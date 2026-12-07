defmodule Foreman.Repo.Migrations.ExtendMessageQueue do
  use Ecto.Migration

  def up do
    drop_indexes()
    drop constraint(:queued_notes, :queued_notes_kind)
    drop constraint(:queued_notes, :queued_notes_state)

    alter table(:queued_notes) do
      add :sender_id, references(:agent_sessions, type: :uuid, on_delete: :nilify_all)
      add :hold_until, :utc_datetime_usec
      add :entered_at, :utc_datetime_usec
    end

    execute """
    UPDATE #{prefix() || "public"}.queued_notes SET state = CASE state
      WHEN 'queued' THEN 'waiting' WHEN 'sending' THEN 'typing'
      WHEN 'sent' THEN 'sent_started' WHEN 'failed' THEN 'failed_while_typing'
      WHEN 'withdrawn' THEN 'cancelled' END
    """

    create constraint(:queued_notes, :queued_notes_kind,
             check:
               "kind IN ('answer', 'relaunch', 'card_question', 'message', 'note_to_all', 'cli_send')"
           )

    create constraint(:queued_notes, :queued_notes_state,
             check:
               "state IN ('waiting', 'typing', 'entered', 'sent_started', 'sent_not_started', 'not_entered', 'expired', 'cancelled', 'session_ended', 'failed_while_typing')"
           )

    create index(:queued_notes, [:request_id], where: "request_id IS NOT NULL")
    open_indexes("'waiting', 'typing', 'entered'")
  end

  def down do
    drop_indexes()
    drop constraint(:queued_notes, :queued_notes_kind)
    drop constraint(:queued_notes, :queued_notes_state)

    execute """
    UPDATE #{prefix() || "public"}.queued_notes SET state = CASE state
      WHEN 'waiting' THEN 'queued' WHEN 'typing' THEN 'sending'
      WHEN 'entered' THEN 'sent' WHEN 'sent_started' THEN 'sent'
      WHEN 'sent_not_started' THEN 'sent' WHEN 'not_entered' THEN 'failed'
      WHEN 'failed_while_typing' THEN 'failed' ELSE 'withdrawn' END,
      kind = CASE WHEN kind = 'relaunch' THEN kind ELSE 'answer' END
    """

    alter table(:queued_notes) do
      remove :sender_id
      remove :hold_until
      remove :entered_at
    end

    create constraint(:queued_notes, :queued_notes_kind, check: "kind IN ('answer', 'relaunch')")

    create constraint(:queued_notes, :queued_notes_state,
             check: "state IN ('queued', 'sending', 'sent', 'failed', 'withdrawn')"
           )

    create unique_index(:queued_notes, [:request_id], where: "request_id IS NOT NULL")
    open_indexes("'queued', 'sending'")
  end

  defp drop_indexes do
    drop index(:queued_notes, [:request_id])
    drop index(:queued_notes, [:coordinator_id])
    drop index(:queued_notes, [:subject_id], name: :queued_notes_open_relaunch_index)
  end

  defp open_indexes(states) do
    create index(:queued_notes, [:coordinator_id], where: "state IN (#{states})")

    create unique_index(:queued_notes, [:subject_id],
             name: :queued_notes_open_relaunch_index,
             where: "kind = 'relaunch' AND state IN (#{states})"
           )
  end
end
