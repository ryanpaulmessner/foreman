defmodule ForemanWeb.SessionMessageLiveTest do
  @moduledoc "Send message on the session page waits and sends (fm-jsa.5): one test per state."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, QueuedNotes, Repo}

  # A stand-in tmux: the server answers, the session's pane %5 exists, and no key is typed
  # by the page itself (the message queue types; the tests run it with fakes).
  setup do
    test = self()

    runner = fn "tmux", args, _ ->
      send(test, {:tmux, args})
      command = Enum.find(args, &(&1 in ~w(list-panes capture-pane send-keys list-clients)))
      format = Enum.find(args, "", &String.contains?(&1, "pane_id"))

      cond do
        command == "send-keys" -> flunk("the page typed into the pane: #{inspect(args)}")
        format =~ "@build" -> {"", 0}
        format =~ "pane_current_path" -> {Enum.join(["%5", "w", "1", "1", "", ""], "\t"), 0}
        command == "list-panes" -> {Enum.join(["%5", "@1", "s", "w", "1"], "\t"), 0}
        true -> {"", 0}
      end
    end

    Application.put_env(:foreman, :session_controls_tmux,
      runner: runner,
      key_delay: 0,
      chunk_delay: 0,
      platform: :none
    )

    on_exit(fn ->
      Application.put_env(:foreman, :session_controls_tmux, runner: &Foreman.TestTmux.no_panes/3)
    end)

    row =
      agent_session(name: "epic", kind: "epic_coordinator", harness: "claude", pane_id: "%5")
      |> set_state("working")

    %{row: row}
  end

  defp set_state(row, state),
    do: row |> Ecto.Changeset.change(state: state, state_at: DateTime.utc_now()) |> Repo.update!()

  defp open(conn, row) do
    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    view
  end

  defp send_text(view, text),
    do: view |> form("#session-message-form", message: %{text: text}) |> render_submit()

  defp run_queue(type) do
    QueuedNotes.run(
      ready: fn _, _ -> :ok end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: type
    )
  end

  # A stored message in `state`, as the queue leaves it.
  defp note(row, state, attrs \\ []) do
    now = DateTime.utc_now()

    Repo.insert!(
      struct(
        %QueuedNotes.Note{
          kind: "message",
          state: state,
          coordinator_id: row.id,
          text: "Check the build",
          question_text: "Check the build",
          entered_at: now,
          claimed_at: now,
          done_at: now
        },
        attrs
      )
    )
  end

  test "empty: the box and Send are on for a working session", %{conn: conn, row: row} do
    view = open(conn, row)
    assert has_element?(view, "#session-message-form label", "Message to epic")
    assert has_element?(view, "#session-message-send:not([disabled])")
    refute has_element?(view, "[id^='session-message-waiting-']")
    refute has_element?(view, "#session-message-sent")
    refute has_element?(view, "#session-unavailable", "Send message")
  end

  test "empty: Send is on at a permission dialog, and the panel says to answer in the terminal",
       %{conn: conn, row: row} do
    {:ok, row, _} = AgentSessions.fire(row, :permission_prompt)
    view = open(conn, row)
    assert has_element?(view, "#session-next-step", "It waits for a permission answer")
    assert has_element?(view, "#session-message-send:not([disabled])")
  end

  test "waiting: Send on a working session shows the line with Cancel and turns the box off",
       %{conn: conn, row: row} do
    view = open(conn, row)
    send_text(view, "Check the build")

    note = Foreman.SessionMessages.latest(row.id)
    assert note.state == "waiting"

    assert has_element?(
             view,
             "#session-message-waiting-#{note.id}",
             "Waiting to send: epic is working."
           )

    assert has_element?(view, "#session-message-cancel-#{note.id}", "Cancel")
    assert has_element?(view, "#session-message-form input[disabled]")
    assert has_element?(view, "#session-message-send[disabled]")
    refute has_element?(view, "#session-message-form input[value='Check the build']")
    refute has_element?(view, "#session-result")

    # A reload keeps it.
    reloaded = open(conn, row)
    assert has_element?(reloaded, "#session-message-waiting-#{note.id}")
    assert has_element?(reloaded, "#session-message-send[disabled]")
  end

  test "waiting: an idle session with text in its prompt shows the draft line, then the working line",
       %{conn: conn, row: row} do
    row = set_state(row, "idle")
    view = open(conn, row)
    send_text(view, "Check the build")
    note = Foreman.SessionMessages.latest(row.id)

    QueuedNotes.run(
      ready: fn _, _ -> {:error, :prompt_busy} end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn _, _, _ -> flunk("typed over a draft") end
    )

    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#session-message-waiting-#{note.id}",
             "Waiting to send: epic has text in its prompt."
           )

    refute has_element?(view, "#session-message-waiting-#{note.id}", "is working")
    assert has_element?(view, "#session-message-cancel-#{note.id}", "Cancel")

    # A reload keeps the draft line.
    assert has_element?(
             open(conn, row),
             "#session-message-waiting-#{note.id}",
             "Waiting to send: epic has text in its prompt."
           )

    # Ryan sends his draft and the session works: the line follows.
    set_state(row, "working")
    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#session-message-waiting-#{note.id}",
             "Waiting to send: epic is working."
           )
  end

  test "waiting: the queue types it one time when the session is idle, then the line is Sent",
       %{conn: conn, row: row} do
    view = open(conn, row)
    send_text(view, "Check the build")
    note = Foreman.SessionMessages.latest(row.id)
    owner = self()
    typed = fn source, text, _ -> send(owner, {:typed, source.target, text}) && :entered end

    run_queue(typed)
    refute_received {:typed, _, _}

    set_state(row, "idle")
    run_queue(typed)
    assert_received {:typed, "%5", "Check the build"}
    run_queue(typed)
    refute_received {:typed, _, _}

    send(view.pid, :reconcile)
    refute has_element?(view, "#session-message-waiting-#{note.id}")
    assert has_element?(view, "#session-message-sent", "Sent just now.")
    assert has_element?(view, "#session-message-send:not([disabled])")
  end

  test "Cancel removes the waiting line and puts the text back in the box", %{
    conn: conn,
    row: row
  } do
    view = open(conn, row)
    send_text(view, "Check the build")
    note = Foreman.SessionMessages.latest(row.id)

    view |> element("#session-message-cancel-#{note.id}") |> render_click()

    refute has_element?(view, "#session-message-waiting-#{note.id}")
    assert has_element?(view, "#session-message-form input[value='Check the build']")
    assert has_element?(view, "#session-message-send:not([disabled])")
    assert QueuedNotes.get(note.id).state == "cancelled"
  end

  test "sent: 'Sent <time> ago.' for 10 s, then the empty state", %{conn: conn, row: row} do
    row = set_state(row, "idle")
    note = note(row, "sent_started", entered_at: DateTime.add(DateTime.utc_now(), -2))
    view = open(conn, row)
    assert has_element?(view, "#session-message-sent", "Sent just now.")
    assert has_element?(view, "#session-message-sent time[datetime]")

    # The page sets a timer for the end of the 10 s (about 8 s left here).
    timer = :sys.get_state(view.pid).socket.assigns.message_timer
    assert Process.read_timer(timer) in 7_000..8_100

    # Ten seconds later the page's timer clears it.
    note
    |> Ecto.Changeset.change(entered_at: DateTime.add(DateTime.utc_now(), -11))
    |> Repo.update!()

    send(view.pid, :message_line)
    refute has_element?(view, "#session-message-sent")
    refute has_element?(view, "[id^='session-message-result-']")
    assert has_element?(view, "#session-message-send:not([disabled])")
  end

  test "sent: Enter went in and the start is not seen yet shows Sent", %{conn: conn, row: row} do
    note(set_state(row, "idle"), "entered")
    view = open(conn, row)
    assert has_element?(view, "#session-message-sent", "Sent just now.")
  end

  test "sent, not started: the card's line with Focus terminal", %{conn: conn, row: row} do
    note = note(set_state(row, "idle"), "sent_not_started")
    view = open(conn, row)

    assert has_element?(
             view,
             "#session-message-result-#{note.id}.bb-status-info",
             "Sent. epic did not start to work on it."
           )

    assert has_element?(view, "#session-message-focus-#{note.id}", "Focus terminal")
    refute has_element?(view, "#session-message-sent")

    view |> element("#session-message-focus-#{note.id}") |> render_click()
    assert has_element?(view, "#session-result", "No terminal is attached.")
  end

  test "not entered: the line, for a message, with Focus terminal", %{conn: conn, row: row} do
    note = note(set_state(row, "idle"), "not_entered")
    view = open(conn, row)

    assert has_element?(
             view,
             "#session-message-result-#{note.id}.bb-status-error",
             "Not sent: epic's prompt had other text. The message is in its prompt box without Enter."
           )

    assert has_element?(view, "#session-message-focus-#{note.id}", "Focus terminal")
    assert has_element?(view, "#session-message-send:not([disabled])")
  end

  test "failed while typing: the message line with Focus terminal", %{conn: conn, row: row} do
    note = note(set_state(row, "idle"), "failed_while_typing")
    view = open(conn, row)

    assert has_element?(
             view,
             "#session-message-result-#{note.id}.bb-status-error",
             "The message may not have been sent. The board stopped while typing it."
           )

    assert has_element?(view, "#session-message-focus-#{note.id}", "Focus terminal")
  end

  test "session ended: the ended line, for a message, with the text in the copy field", %{
    conn: conn,
    row: row
  } do
    view = open(conn, row)
    send_text(view, "Check the build")
    note = Foreman.SessionMessages.latest(row.id)

    AgentSessions.end_session(row)
    QueuedNotes.run()
    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#session-message-result-#{note.id}.bb-status-error",
             "The session has ended, so the board cannot send this message. Copy it and paste it in the agent's chat."
           )

    assert has_element?(
             view,
             ~s(#session-message-copy-#{note.id} input[value="Check the build"])
           )

    refute has_element?(view, "#session-message-form")
    refute has_element?(view, "#session-message-focus-#{note.id}")
  end

  test "a second Send while one waits is refused and nothing more is queued", %{
    conn: conn,
    row: row
  } do
    view = open(conn, row)
    send_text(view, "First")
    render_submit(view, "send-message", %{"message" => %{"text" => "Second"}})

    assert has_element?(view, "#session-result", "a message already waits")

    assert [%{state: "waiting", question_text: "First"}] =
             Repo.all(QueuedNotes.Note) |> Enum.filter(&(&1.coordinator_id == row.id))
  end
end
