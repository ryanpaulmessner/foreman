defmodule Foreman.FinishNotificationRecord do
  @moduledoc "A decided finish notification: one row per session and finish time."
  use Ecto.Schema

  schema "session_finish_notifications" do
    field :session_id, :binary_id
    field :finished_at, :utc_datetime_usec
    field :state, :string
    field :title, :string
    field :body, :string
    field :decided_at, :utc_datetime_usec
  end
end
