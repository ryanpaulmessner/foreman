defmodule Foreman.SessionMessages do
  @moduledoc """
  Send message on the session page (safe-send spec, decisions 1 and 4). The text goes
  to the message queue as kind `message`, from Ryan (no sender, no tag), held until it
  is sent, cancelled or the session ends. One message waits per session at a time.
  `Foreman.QueuedNotes.run/1` types it when the session is idle with an empty box.
  """
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, QueuedNotes, Repo}
  alias Foreman.QueuedNotes.Note

  @waiting ~w(waiting typing)

  @doc """
  Queue `text` for `row` through the lifecycle's `message` event. The row lock it takes
  lasts until this transaction ends, so two Sends cannot both wait. Returns
  `{:ok, note}`, `{:error, :answer_required}`, `{:error, :message_waiting}` or
  `{:error, :invalid}` for a dead session.
  """
  def send(%AgentSession{} = row, text, opts \\ []) do
    with {:ok, _} <- Foreman.ChatPrompt.typed(text) do
      Repo.transaction(fn ->
        with {:ok, locked, [queue: :message]} <- AgentSessions.fire(row, :message),
             {:ok, note} <- enqueue_locked(locked, text, opts) do
          note
        else
          {:error, {:invalid, _, _}} -> Repo.rollback(:invalid)
          {:error, reason} -> Repo.rollback(reason)
        end
      end)
    end
  end

  # `text` is kept as typed in `question_text`, so Cancel puts back exactly that.
  defp enqueue_locked(%AgentSession{} = row, text, opts) do
    if waiting?(row.id) do
      {:error, :message_waiting}
    else
      QueuedNotes.enqueue(
        %{session: row, question_text: text},
        nil,
        "message",
        text,
        :infinity,
        opts
      )
    end
  end

  @doc "Cancel a waiting message to `session_id`; returns the text to put back in the box."
  def cancel(session_id, note_id) do
    with {id, ""} <- Integer.parse(to_string(note_id)),
         %Note{kind: "message", coordinator_id: ^session_id} = note <- QueuedNotes.get(id),
         {:ok, _} <- QueuedNotes.withdraw(note.id) do
      {:ok, QueuedNotes.question_text(note)}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc "The newest Send message to the session, with its target preloaded."
  def latest(session_id) do
    Repo.one(
      from n in Note,
        where: n.coordinator_id == ^session_id and n.kind == "message",
        order_by: [desc: n.id],
        limit: 1,
        preload: :coordinator
    )
  end

  defp waiting?(session_id) do
    Repo.exists?(
      from n in Note,
        where: n.coordinator_id == ^session_id and n.kind == "message" and n.state in @waiting
    )
  end
end
