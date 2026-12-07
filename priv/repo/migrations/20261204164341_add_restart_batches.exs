defmodule Foreman.Repo.Migrations.AddRestartBatches do
  use Ecto.Migration

  # New tables only: the code before this migration never reads them, so it can run
  # while that code serves pages.
  def change do
    create table(:tmux_servers, primary_key: false) do
      add :socket, :text, primary_key: true
      add :started_at, :utc_datetime_usec, null: false
    end

    create table(:restart_batches) do
      add :state, :text, null: false
      add :restarted_at, :utc_datetime_usec, null: false
      add :tmux_socket, :text, null: false
    end

    create constraint(:restart_batches, :restart_batches_state,
             check:
               "state IN ('offered', 'resuming', 'done', 'dismissed', 'expired', 'interrupted')"
           )

    # At most one batch is open.
    create unique_index(:restart_batches, ["(true)"],
             name: :restart_batches_one_open_index,
             where: "state IN ('offered', 'resuming', 'done')"
           )

    create table(:restart_batch_rows, primary_key: false) do
      add :batch_id, references(:restart_batches, on_delete: :delete_all),
        primary_key: true,
        null: false

      add :session_id, references(:agent_sessions, type: :binary_id, on_delete: :delete_all),
        primary_key: true,
        null: false

      add :checked, :boolean, null: false
      add :result, :text, null: false
      add :reason, :text
    end

    create constraint(:restart_batch_rows, :restart_batch_rows_result,
             check:
               "result IN ('waiting', 'starting', 'resumed', 'not_resumed', 'unconfirmed', 'skipped')"
           )

    create index(:restart_batch_rows, [:session_id])
  end
end
