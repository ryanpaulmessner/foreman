defmodule Foreman.Repo.Migrations.AddStartedAtToRestartBatchRows do
  use Ecto.Migration

  # A new nullable column and an index: the code before this migration never writes a
  # `starting` row and does not select the column, so it can run while that code serves
  # pages.
  def change do
    alter table(:restart_batch_rows) do
      # When the board started the row's session (spec decision 4: the 60 s and 2 s rules
      # hold across a board restart).
      add :started_at, :utc_datetime_usec
    end

    # At most one row of a batch is starting.
    create unique_index(:restart_batch_rows, [:batch_id],
             name: :restart_batch_rows_one_starting_index,
             where: "result = 'starting'"
           )
  end
end
