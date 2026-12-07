defmodule Foreman.Repo.Migrations.AddStatusEvidenceToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :report_state, :text
      add :report_seq, :bigint
      add :report_at, :utc_datetime_usec
      add :status_signal, :text
      add :status_rule, :text
    end
  end
end
