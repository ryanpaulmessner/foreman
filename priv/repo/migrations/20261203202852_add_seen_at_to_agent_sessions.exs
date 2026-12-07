defmodule Foreman.Repo.Migrations.AddSeenAtToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :seen_at, :utc_datetime_usec
    end
  end
end
