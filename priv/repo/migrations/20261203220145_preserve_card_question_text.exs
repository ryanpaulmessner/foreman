defmodule Foreman.Repo.Migrations.PreserveCardQuestionText do
  use Ecto.Migration

  def change do
    alter table(:queued_notes) do
      add :question_text, :text
    end
  end
end
