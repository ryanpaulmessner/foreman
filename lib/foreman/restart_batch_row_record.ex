defmodule Foreman.RestartBatchRowRecord do
  @moduledoc """
  One session in a restart batch: its check and its result (owned by
  `Foreman.RestartBatchRow`). `reason` is why a waiting row is not checked by default
  (`idle`, `paid_model`), or the board's text for why it cannot resume.
  """
  use Ecto.Schema

  @primary_key false
  schema "restart_batch_rows" do
    belongs_to :batch, Foreman.RestartBatchRecord, primary_key: true
    belongs_to :session, Foreman.AgentSession, type: :binary_id, primary_key: true
    field :checked, :boolean
    field :result, :string
    field :reason, :string
  end
end
