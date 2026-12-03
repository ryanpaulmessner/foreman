defmodule Foreman.Repo.Migrations.AddMergeAttemptGeneration do
  use Ecto.Migration

  def change do
    alter table(:merge_actions) do
      add :attempt, :integer, null: false, default: 1
    end
  end
end
