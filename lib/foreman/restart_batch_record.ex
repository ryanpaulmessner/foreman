defmodule Foreman.RestartBatchRecord do
  @moduledoc """
  A stored restart batch (spec decision 3): the sessions that ended in one tmux restart.
  `state` is owned by `Foreman.RestartBatch`; at most one batch is open (offered,
  resuming or done), which a partial unique index enforces.
  """
  use Ecto.Schema

  schema "restart_batches" do
    field :state, :string
    field :restarted_at, :utc_datetime_usec
    field :tmux_socket, :string
    has_many :rows, Foreman.RestartBatchRowRecord, foreign_key: :batch_id
  end
end
