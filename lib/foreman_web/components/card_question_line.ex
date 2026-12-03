defmodule ForemanWeb.CardQuestionLine do
  @moduledoc "A card question's stored queue result."
  use ForemanWeb, :html
  alias Fluxon.Components.Button

  attr :note, :map, required: true
  attr :prefix, :string, default: ""
  attr :event, :string, default: "resolve"

  def line(assigns) do
    assigns = assign(assigns, name: assigns.note.coordinator.name, id: assigns.note.request_id)

    ~H"""
    <ForemanWeb.StatusLine.status_line
      :if={@note.state in ["waiting", "typing"]}
      id={@prefix <> "card-question-waiting-" <> @id}
      kind={:info}
    >
      Waiting to send: {@name} is working.
      <Button.button
        :if={@note.state == "waiting"}
        id={@prefix <> "card-question-cancel-" <> @id}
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
      id={@prefix <> "card-question-result-" <> @id}
      kind={if(@note.state == "sent_not_started", do: :info, else: :error)}
    >
      <%= case @note.state do %>
        <% "sent_not_started" -> %>
          Sent. {@name} did not start to work on it.
        <% "not_entered" -> %>
          Not sent: {@name}'s prompt had other text. The question is in its prompt box without Enter.
        <% "session_ended" -> %>
          The session that asked has ended, so the board cannot send this question. Copy it and paste it in the agent's chat.
        <% "failed_while_typing" -> %>
          The question may not have been sent. The board stopped while typing it.
      <% end %>
      <Button.button
        :if={@note.state != "session_ended"}
        id={@prefix <> "card-question-focus-" <> @id}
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
      id={@prefix <> "card-question-copy-" <> @id}
      value={"[card question #{@id}] " <> Foreman.QueuedNotes.question_text(@note)}
      label="Question to copy"
    />
    """
  end
end
