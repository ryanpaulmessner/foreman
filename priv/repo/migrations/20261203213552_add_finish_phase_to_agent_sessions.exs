defmodule Foreman.Repo.Migrations.AddFinishPhaseToAgentSessions do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :finish_phase, :string
    end

    create constraint(:agent_sessions, :agent_sessions_finish_phase,
             check: "finish_phase IN ('launching', 'resuming')"
           )
  end
end
