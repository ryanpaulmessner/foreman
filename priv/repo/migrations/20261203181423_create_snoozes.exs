defmodule Foreman.Repo.Migrations.CreateSnoozes do
  use Ecto.Migration

  def change do
    create table(:snoozes) do
      add :subject_type, :text, null: false
      add :subject_id, :uuid, null: false
      add :until, :utc_datetime_usec, null: false
      add :state, :text, null: false
      add :woke_reason, :text
      add :woke_at, :utc_datetime_usec
      add :os_notified_at, :utc_datetime_usec
    end

    create constraint(:snoozes, :snoozes_subject_type,
             check: "subject_type IN ('card', 'session')"
           )

    create constraint(:snoozes, :snoozes_state, check: "state IN ('snoozed', 'woke', 'ended')")

    create constraint(:snoozes, :snoozes_wake,
             check:
               "(state = 'woke' AND woke_at IS NOT NULL AND woke_reason IS NOT NULL AND woke_reason IN ('time', 'by_hand', 'early')) OR (state <> 'woke' AND woke_at IS NULL AND woke_reason IS NULL)"
           )

    create unique_index(:snoozes, [:subject_type, :subject_id],
             where: "state = 'snoozed'",
             name: :snoozes_open_subject_index
           )

    create index(:snoozes, [:until], where: "state = 'snoozed'")
  end
end
