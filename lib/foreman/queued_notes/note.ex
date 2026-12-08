defmodule Foreman.QueuedNotes.Note do
  @moduledoc """
  A message the board types into a target session's pane once its prompt is idle.
  `state` is a `Foreman.QueuedNote` state, written only by `Foreman.QueuedNotes`.
  """
  use Ecto.Schema

  @foreign_key_type :binary_id
  schema "queued_notes" do
    field :kind, :string
    field :state, :string
    belongs_to :coordinator, Foreman.AgentSession
    # The ended session the note is about.
    belongs_to :subject, Foreman.AgentSession
    belongs_to :request, Foreman.Requests.Request
    belongs_to :sender, Foreman.AgentSession
    field :hold_until, :utc_datetime_usec
    field :entered_at, :utc_datetime_usec
    # The whole message as typed, prefix included.
    field :text, :string
    field :question_text, :string
    field :reason, :string
    field :claimed_at, :utc_datetime_usec
    # When a check last found the target idle with text in its prompt (`prompt_text` event).
    field :prompt_text_at, :utc_datetime_usec
    field :done_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end
end
