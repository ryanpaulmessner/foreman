defmodule Foreman.CoordinatorNote do
  @moduledoc """
  Notes to known sessions, found by their `agent_sessions` row. A note to all coordinators
  goes through the message queue (`send/4`); a board note to one session (`send_to/3`) is
  one-shot.
  """
  import Ecto.Query
  alias Foreman.{AgentSession, Repo}

  def send(actor, session, text, opts \\ [])

  @doc """
  A note to all coordinators and registered sessions (safe-send decision 4): one queue
  message per target, kind `note_to_all`, held 10 min by `Foreman.QueuedNotes`. The sender
  is not a target, and a pane shared by two names gets one note. One queue check runs at
  once for the new notes: an idle target is typed and an ended one closes as ended before
  this returns.

  Returns `{:ok, result}`: `results/1` without `text`; `skipped` also names a shared pane's
  second name with reason `already_delivered`.
  """
  def send("claude", session, text, opts) do
    with true <- valid_text?(session) and valid_text?(text),
         {:ok, message} <- Foreman.ChatPrompt.typed("[foreman note from #{session}] #{text}") do
      sender = Foreman.AgentSessions.live_by_name(session)

      {ids, aliases, _} =
        recipients()
        |> Enum.reject(&(&1.name == session))
        |> Enum.reduce({[], [], MapSet.new()}, fn row, {ids, aliases, seen} ->
          source = Foreman.RequestSource.source(row)
          key = {source.server, source.target}

          if is_nil(row.ended_at) and MapSet.member?(seen, key) do
            alias_row = %{name: row.name, pane: source.target, reason: "already_delivered"}
            {ids, [alias_row | aliases], seen}
          else
            {:ok, note} =
              Foreman.QueuedNotes.enqueue(row, sender, "note_to_all", message, :default, opts)

            seen = if row.ended_at, do: seen, else: MapSet.put(seen, key)
            {[note.id | ids], aliases, seen}
          end
        end)

      ids = Enum.reverse(ids)
      if ids != [], do: Foreman.QueuedNotes.run(Keyword.put(opts, :ids, ids))
      result = results(ids)
      {:ok, %{Map.delete(result, :text) | skipped: result.skipped ++ Enum.reverse(aliases)}}
    else
      _ -> {:error, :invalid_note}
    end
  end

  def send(_, _, _, _), do: {:error, :coordinator_only}

  @doc """
  The result list of one note to all, read from its queue messages (`note_ids`, in send
  order; other kinds are ignored). `targets` lists each target with its `name`, `pane`,
  `session_id`, `note_id`, `state` (`sent`, `waiting`, `ended`, `expired`, `not_entered`,
  `failed_while_typing` or `cancelled`) and `at` (when it was typed or ended). `delivered`,
  `waiting` and `skipped` group the same targets under the keys callers read before
  fm-jsa.6. `text` is the note without its tag.
  """
  def results(note_ids) do
    notes =
      Repo.all(
        from n in Foreman.QueuedNotes.Note,
          where: n.id in ^note_ids and n.kind == "note_to_all",
          preload: :coordinator
      )
      |> Map.new(&{&1.id, &1})

    targets =
      for id <- note_ids, note = notes[id] do
        %{
          name: note.coordinator.name,
          pane: Foreman.RequestSource.source(note.coordinator).target,
          session_id: note.coordinator_id,
          note_id: note.id,
          state: result_state(note.state),
          at: result_at(note)
        }
      end

    pick = fn states -> for t <- targets, t.state in states, do: Map.take(t, [:name, :pane]) end

    %{
      text:
        case Enum.find_value(note_ids, &notes[&1]) do
          nil -> nil
          note -> String.replace(note.text, ~r/^\[foreman note from [^\]]*\] /, "")
        end,
      targets: targets,
      delivered: pick.(["sent"]),
      waiting: pick.(["waiting"]),
      skipped:
        for(
          t <- targets,
          t.state not in ["sent", "waiting"],
          do: %{name: t.name, pane: t.pane, reason: skip_reason(t.state)}
        )
    }
  end

  @doc "A note's queue state as its result-list state."
  def result_state(state) when state in ["waiting", "typing"], do: "waiting"

  def result_state(state) when state in ["entered", "sent_started", "sent_not_started"],
    do: "sent"

  def result_state("session_ended"), do: "ended"
  def result_state(state), do: state

  defp result_at(%{state: state, entered_at: at})
       when state in ["entered", "sent_started", "sent_not_started"],
       do: at

  defp result_at(%{state: state}) when state in ["waiting", "typing"], do: nil
  defp result_at(%{done_at: at}), do: at

  defp skip_reason("ended"), do: "session_ended"
  defp skip_reason(state), do: state

  @doc """
  One note from the board to the session `name` (its live row, else its latest). Returns `:ok` or
  `{:error, reason}`: `:not_registered`, `:session_ended`, `:invalid_note`, or a pane
  reason such as `:prompt_busy` or `:window_gone`. Never queued.
  """
  def send_to(name, text, opts \\ []) do
    with true <- valid_text?(name) and valid_text?(text),
         {:ok, message} <- Foreman.ChatPrompt.typed("[foreman note from board] #{text}") do
      row =
        Repo.one(
          from s in AgentSession,
            where: s.name == ^name,
            order_by: [desc: is_nil(s.ended_at), desc: s.started_at],
            limit: 1
        )

      cond do
        is_nil(row) -> {:error, :not_registered}
        row.ended_at -> {:error, :session_ended}
        true -> deliver(Foreman.RequestSource.source(row), message, opts)
      end
    else
      _ -> {:error, :invalid_note}
    end
  end

  defp deliver(target, message, opts), do: Foreman.SessionTmux.reply_source(target, message, opts)

  defp recipients do
    registered =
      from r in "sessions",
        where:
          r.repo_key == "__foreman__" and r.bead_id == "registered" and
            not is_nil(r.agent_session_id),
        select: r.agent_session_id

    Repo.all(
      from s in AgentSession,
        where: s.id in subquery(registered) or s.kind in ["main_coordinator", "epic_coordinator"],
        distinct: s.name,
        order_by: [asc: s.name, desc: is_nil(s.ended_at), desc: s.started_at]
    )
    |> Enum.sort_by(& &1.started_at, DateTime)
  end

  defp valid_text?(text),
    do:
      is_binary(text) and String.valid?(text) and String.trim(text) != "" and
        not String.contains?(text, <<0>>)
end
