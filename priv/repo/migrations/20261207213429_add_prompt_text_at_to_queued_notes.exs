defmodule Foreman.Repo.Migrations.AddPromptTextAtToQueuedNotes do
  use Ecto.Migration

  # When a check last found a waiting message's target idle with text in its prompt
  # (fm-jsa.10). A nullable column with no default: no table rewrite, and the old code,
  # which selects its own named fields, keeps serving while this runs. Null reads as
  # "held because the target works", today's line.
  def change do
    alter table(:queued_notes) do
      add :prompt_text_at, :utc_datetime_usec
    end
  end
end
