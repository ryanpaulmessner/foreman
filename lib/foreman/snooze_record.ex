defmodule Foreman.SnoozeRecord do
  @moduledoc "Stored snooze history; at most one open row per subject."
  use Ecto.Schema

  schema "snoozes" do
    field :subject_type, :string
    field :subject_id, :binary_id
    field :until, :utc_datetime_usec
    field :state, :string
    field :woke_reason, :string
    field :woke_at, :utc_datetime_usec
    field :os_notified_at, :utc_datetime_usec
  end
end
