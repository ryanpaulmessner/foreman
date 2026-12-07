defmodule Foreman.Repo.Migrations.AddSessionEndReason do
  use Ecto.Migration

  def change do
    alter table(:agent_sessions) do
      add :end_reason, :text
      add :ended_from, :text
    end
  end
end
