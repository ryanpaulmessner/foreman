defmodule Foreman.Repo.Migrations.AddReportStartedAtToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :report_started_at, :utc_datetime_usec
    end
  end
end
