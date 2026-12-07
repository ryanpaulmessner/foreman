defmodule Foreman.CardMessages do
  @moduledoc "Append-only conversation on a pending request; never resolves the request."
  import Ecto.Query
  alias Foreman.{CardMessage, Repo, Requests}

  def ask(id, body, opts \\ []) do
    if text?(body, 1_900) do
      pending(id, :card_question, fn request, [send: :prompt] ->
        with false <- question_waiting?(id),
             source when not is_nil(source) <- Foreman.RequestSource.row(request) do
          Foreman.QueuedNotes.enqueue(
            %{session: source, request_id: request.id, question_text: body},
            nil,
            "card_question",
            "[card question #{id}] " <> body,
            :infinity,
            opts
          )
        else
          true -> {:error, :question_waiting}
          nil -> {:error, :source_unknown}
          error -> error
        end
      end)
    else
      {:error, :invalid_message}
    end
  end

  def cancel_question(request_id, note_id) do
    case Foreman.QueuedNotes.get(note_id) do
      %{kind: "card_question", request_id: ^request_id} = note ->
        with {:ok, _} <- Foreman.QueuedNotes.withdraw(note.id),
             do: {:ok, Foreman.QueuedNotes.question_text(note)}

      _ ->
        {:error, :not_found}
    end
  end

  defp question_waiting?(id) do
    Repo.exists?(
      from n in Foreman.QueuedNotes.Note,
        where:
          n.request_id == ^id and n.kind == "card_question" and
            n.state in ["waiting", "typing", "entered"]
    )
  end

  @author_separator " · "

  @doc """
  The name a card shows for a message author: "Ryan", the replying session,
  or "Agent" for a reply without a session. Never the actor word.
  """
  def author_name("ryan"), do: "Ryan"

  def author_name(author) do
    case String.split(author, @author_separator, parts: 2) do
      [_actor, session] -> session
      [_actor] -> "Agent"
    end
  end

  def reply(id, actor, session, body) do
    if text?(actor, 200) and (is_nil(session) or text?(session, 500)) and text?(body, 20_000) do
      author = Enum.join(Enum.reject([actor, session], &is_nil/1), @author_separator)

      pending(id, :card_reply, fn request, [record: :message] ->
        {:ok, _} = Foreman.Snoozes.wake("card", request.id, :changed)
        insert(request, author, body)
      end)
    else
      {:error, :invalid_message}
    end
  end

  def questioned?(id),
    do: Repo.exists?(from m in CardMessage, where: m.request_id == ^id and m.author == "ryan")

  def versions(ids) do
    Repo.all(
      from m in CardMessage,
        where: m.request_id in ^ids,
        group_by: m.request_id,
        select: {m.request_id, max(m.id)}
    )
    |> Map.new()
  end

  def list_many(ids) do
    Repo.all(from m in CardMessage, where: m.request_id in ^ids, order_by: m.id)
    |> Enum.group_by(& &1.request_id)
  end

  def list(id) do
    case Ecto.UUID.cast(id) do
      {:ok, id} -> Repo.all(from m in CardMessage, where: m.request_id == ^id, order_by: m.id)
      _ -> []
    end
  end

  defp text?(text, max),
    do:
      is_binary(text) and String.valid?(text) and byte_size(text) <= max and
        String.trim(text) != "" and not String.contains?(text, <<0>>)

  defp insert(request, author, body) do
    message = Repo.insert!(%CardMessage{request_id: request.id, author: author, body: body})
    Foreman.Events.broadcast(:requests_changed, request.id)
    {:ok, message}
  end

  defp pending(id, event, fun) do
    case Repo.transaction(fn ->
           case Requests.get(id) do
             nil ->
               {:error, :not_found}

             request ->
               Foreman.SessionWaiting.lock(request.repo_key)

               case Requests.get(id) do
                 %{state: "pending"} = request ->
                   {:pending, effects} =
                     Foreman.Request.step(:pending, event, Requests.context(request))

                   fun.(request, effects)

                 _ ->
                   {:error, :request_finished}
               end
           end
         end) do
      {:ok, result} -> result
      {:error, reason} -> {:error, reason}
    end
  end
end
