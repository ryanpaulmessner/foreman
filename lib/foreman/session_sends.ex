defmodule Foreman.SessionSends do
  @moduledoc """
  `foreman send` on the board (safe-send spec, decisions 7 and 8). A live session sends a
  message to another live session through the message queue, as kind `cli_send`.

  The board finds the sender the way it finds the session behind an ask: its registered
  name, checked against the caller's pane. The caller cannot name another sender. Allowed
  pairs: a coordinator to its own builds and to other coordinators; a build to its own
  coordinator. This module types nothing: `Foreman.QueuedNotes.run/1` types the message
  when the target is idle with an empty prompt box, or it expires at its hold time.
  """
  import Ecto.Query
  alias Foreman.{AgentSession, AgentSessions, QueuedNotes, Repo}
  alias Foreman.QueuedNotes.Note

  @coordinators ~w(main_coordinator epic_coordinator)
  @max_bytes 2_000
  @max_timeout 3_600
  @default_timeout 60

  def default_timeout, do: @default_timeout
  def max_timeout, do: @max_timeout

  @doc "The tag that starts a typed message from `sender` (decision 8)."
  def tag(sender), do: ~s([foreman from #{sender}; reply with: foreman send #{sender} "<text>"])

  @doc """
  Queue a message. `request` has `target`, `text`, optional `timeout` (seconds), and the
  caller's identity (`session`, `tmux_pane`, `tmux_socket`). Returns `{:ok, body}` or
  `{:error, %{error: code, message: text}}`.
  """
  def send(request, opts \\ []) do
    with {:ok, timeout} <- timeout(request["timeout"]),
         {:ok, sender} <- sender(request),
         {:ok, target} <- target(request["target"]),
         :ok <- allowed(sender, target),
         {:ok, text} <- text(sender, request["text"]),
         {:ok, note} <-
           QueuedNotes.enqueue(%{session: target}, sender, "cli_send", text, timeout, opts) do
      {:ok, body(note, target)}
    else
      {:error, %{error: _} = refusal} ->
        {:error, refusal}

      {:error, _} ->
        {:error, refusal("invalid_text", "Send one line of 1 to 2000 bytes with the tag.")}
    end
  end

  @doc """
  The message and its target as they are now. Moves a waiting message to its end state
  when its hold time has passed or its target ended, with the queue's own rules, so the
  caller learns the result at the hold time and not one monitor tick later.
  """
  def status(note_id, opts \\ []) do
    with {id, ""} <- Integer.parse(to_string(note_id)),
         %Note{kind: "cli_send"} <- QueuedNotes.get(id) do
      note = QueuedNotes.settle(id, opts)
      {:ok, body(note, Repo.get!(AgentSession, note.coordinator_id))}
    else
      _ -> {:error, refusal("not_found", "No foreman send message has this id.")}
    end
  end

  @doc "Whether `sender` may send to `target` (decision 7)."
  def allowed?(%AgentSession{} = sender, %AgentSession{} = target) do
    cond do
      sender.id == target.id -> false
      sender.kind in @coordinators and target.kind in @coordinators -> true
      sender.kind in @coordinators -> target.kind == "build" and target.parent_id == sender.id
      sender.kind == "build" -> target.kind in @coordinators and sender.parent_id == target.id
      true -> false
    end
  end

  defp timeout(nil), do: {:ok, @default_timeout}

  defp timeout(seconds) when is_integer(seconds) and seconds in 1..@max_timeout,
    do: {:ok, seconds}

  defp timeout(_),
    do: {:error, refusal("invalid_timeout", "Use a --timeout from 1 to #{@max_timeout} seconds.")}

  defp sender(request) do
    case AgentSessions.resolve_asker(request) do
      {:ok, %AgentSession{ended_at: nil} = sender} ->
        {:ok, sender}

      _ ->
        {:error,
         refusal(
           "unknown_sender",
           "The board does not know the sending session. Set FOREMAN_SESSION to your registered session name."
         )}
    end
  end

  defp target(name) when is_binary(name) and name != "" do
    case AgentSessions.live_by_name(name) do
      %AgentSession{} = target ->
        {:ok, target}

      nil ->
        if Repo.exists?(from s in AgentSession, where: s.name == ^name),
          do: {:error, refusal("session_ended", "#{name} has ended. Nothing was queued.")},
          else:
            {:error,
             refusal("unknown_session", "No live session has the registered name #{name}.")}
    end
  end

  defp target(_), do: {:error, refusal("unknown_session", "Name the session to send to.")}

  defp allowed(sender, target) do
    if allowed?(sender, target),
      do: :ok,
      else:
        {:error,
         refusal(
           "not_allowed",
           "#{sender.name} may not send to #{target.name}. A coordinator may send to its builds " <>
             "and to other coordinators; a build may send to its own coordinator."
         )}
  end

  defp text(sender, text) when is_binary(text) do
    with {:ok, typed} <- Foreman.ChatPrompt.typed(text),
         message = tag(sender.name) <> " " <> typed,
         true <- byte_size(message) <= @max_bytes do
      {:ok, message}
    else
      _ -> {:error, refusal("invalid_text", text_message(sender.name))}
    end
  end

  defp text(sender, _), do: {:error, refusal("invalid_text", text_message(sender.name))}

  defp text_message(name) do
    max = @max_bytes - byte_size(tag(name)) - 1
    "Send one line of 1 to #{max} bytes (2000 with the tag)."
  end

  defp refusal(error, message), do: %{error: error, message: message}

  defp body(note, target) do
    %{
      note_id: note.id,
      state: note.state,
      target: target.name,
      hold_until: note.hold_until,
      entered_at: note.entered_at,
      done_at: note.done_at,
      target_state: if(target.ended_at, do: "ended", else: target.state),
      target_state_at: target.state_at
    }
  end
end
