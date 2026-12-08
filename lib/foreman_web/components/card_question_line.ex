defmodule ForemanWeb.CardQuestionLine do
  @moduledoc """
  A queued message's stored result: a card question on Needs you, or Send message on the
  session page (safe-send UI states; the same copy for the same state). `base` and `key`
  make the element ids; `copy` is the text the session-ended copy field holds.
  """
  use ForemanWeb, :html
  alias Fluxon.Components.Button

  attr :note, :map, required: true
  attr :prefix, :string, default: ""
  attr :event, :string, default: "resolve"
  attr :base, :string, default: "card-question"
  attr :key, :string, default: nil, doc: "id suffix and phx-value-id; the card id by default"
  attr :copy, :string, default: nil, doc: "copy field value; the tagged card question by default"

  attr :subject, :atom,
    default: :question,
    values: [:question, :message],
    doc: "what the lines call the text: a card question, or a Send message"

  def line(assigns) do
    note = assigns.note
    id = assigns.key || note.request_id

    assigns =
      assign(assigns,
        name: note.coordinator.name,
        id: id,
        dom: assigns.prefix <> assigns.base,
        copy:
          assigns.copy ||
            "[card question #{note.request_id}] " <> Foreman.QueuedNotes.question_text(note)
      )

    ~H"""
    <ForemanWeb.StatusLine.status_line
      :if={@note.state in ["waiting", "typing"]}
      id={@dom <> "-waiting-" <> @id}
      kind={:info}
    >
      <%= if Foreman.QueuedNotes.hold_reason(@note) == :prompt_text do %>
        Waiting to send: {@name} has text in its prompt.
      <% else %>
        Waiting to send: {@name} is working.
      <% end %>
      <Button.button
        :if={@note.state == "waiting"}
        id={@dom <> "-cancel-" <> @id}
        type="button"
        size="xs"
        variant="outline"
        phx-click={@event}
        phx-value-id={@id}
        phx-value-action="cancel-question"
        phx-value-note={@note.id}
      >
        Cancel
      </Button.button>
    </ForemanWeb.StatusLine.status_line>
    <ForemanWeb.StatusLine.status_line
      :if={@note.state in ["sent_not_started", "not_entered", "failed_while_typing", "session_ended"]}
      id={@dom <> "-result-" <> @id}
      kind={if(@note.state == "sent_not_started", do: :info, else: :error)}
    >
      <%= case @note.state do %>
        <% "sent_not_started" -> %>
          Sent. {@name} did not start to work on it.
        <% "not_entered" -> %>
          Not sent: {@name}'s prompt had other text. The {@subject} is in its prompt box without Enter.
        <% "session_ended" -> %>
          {if @subject == :message,
            do: "The session has ended",
            else: "The session that asked has ended"}, so the board cannot send this {@subject}. Copy it and paste it in the agent's chat.
        <% "failed_while_typing" -> %>
          The {@subject} may not have been sent. The board stopped while typing it.
      <% end %>
      <Button.button
        :if={@note.state != "session_ended"}
        id={@dom <> "-focus-" <> @id}
        type="button"
        size="xs"
        variant="outline"
        phx-click={@event}
        phx-value-id={@id}
        phx-value-action="go-session"
      >
        Focus terminal
      </Button.button>
    </ForemanWeb.StatusLine.status_line>
    <ForemanWeb.CopyField.copy_field
      :if={@note.state == "session_ended"}
      id={@dom <> "-copy-" <> @id}
      value={@copy}
      label={if(@subject == :message, do: "Message to copy", else: "Question to copy")}
    />
    """
  end
end
