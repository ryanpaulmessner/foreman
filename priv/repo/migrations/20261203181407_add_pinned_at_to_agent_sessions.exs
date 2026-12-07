defmodule Foreman.Repo.Migrations.AddPinnedAtToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :pinned_at, :utc_datetime_usec
    end
  end
end
