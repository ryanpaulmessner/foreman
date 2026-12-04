defmodule Foreman.Repo.Migrations.AddFinishedAtToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :finished_at, :utc_datetime_usec
    end
  end
end
