defmodule Foreman.Repo.Migrations.CreateSessionFinishNotifications do
  use Ecto.Migration

  # One row per decided finish (sessions-polish decision 8): the key is the session and
  # its finish time. A new table only, so the old code keeps serving while it runs. No
  # foreign key: an insert here must take no lock on the session row.
  def change do
    create table(:session_finish_notifications) do
      add :session_id, :uuid, null: false
      add :finished_at, :utc_datetime_usec, null: false
      add :state, :text, null: false
      add :title, :text, null: false
      add :body, :text, null: false
      add :decided_at, :utc_datetime_usec, null: false
    end

    create constraint(:session_finish_notifications, :session_finish_notifications_state,
             check: "state IN ('notified', 'skipped')"
           )

    create unique_index(:session_finish_notifications, [:session_id, :finished_at])
    create index(:session_finish_notifications, [:decided_at], where: "state = 'notified'")
  end
end
