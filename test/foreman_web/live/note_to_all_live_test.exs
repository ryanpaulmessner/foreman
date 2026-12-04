defmodule ForemanWeb.NoteToAllLiveTest do
  @moduledoc "The Sessions page result list for a note to all coordinators (fm-jsa.6)."
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, QueuedNotes, Repo}

  setup do
    parent = self()

    runner = fn "tmux", args, _ ->
      cond do
        "list-panes" in args ->
          {"%1\t@1\tscratch\tidle\t1\n%2\t@2\tscratch\tbusy\t1\n%3\t@3\tscratch\tlate\t1", 0}

        "capture-pane" in args ->
          {"───\n❯\n───", 0}

        "send-keys" in args ->
          send(parent, {:keys, args})
          {"", 0}

        true ->
          {"", 0}
      end
    end

    tmux = [runner: Foreman.TestPromptBox.wrap(runner), key_delay: 0, chunk_delay: 0]
    Application.put_env(:foreman, :session_tree_tmux, tmux)
    on_exit(fn -> Application.delete_env(:foreman, :session_tree_tmux) end)

    rows =
      for {name, pane, state} <- [
            {"coord-idle", "%1", "idle"},
            {"coord-busy", "%2", "working"},
            {"coord-late", "%3", "working"}
          ],
          into: %{} do
        row =
          agent_session(name: name, kind: "epic_coordinator", harness: "claude", pane_id: pane)
          |> Ecto.Changeset.change(state: state)
          |> Repo.update!()

        {name, row}
      end

    ended =
      agent_session(name: "coord-ended", kind: "epic_coordinator", harness: "claude")
      |> AgentSessions.end_session()

    %{rows: Map.put(rows, "coord-ended", ended), tmux: tmux}
  end

  defp send_note(conn) do
    {:ok, view, _} = live(conn, "/sessions")
    view |> element("#note-coordinators") |> render_click()
    view |> form("#coordinator-note-form", note: %{text: "Check reports"}) |> render_submit()
    view
  end

  defp row(id), do: "#note-results #note-target-#{id}"

  defp refresh(view),
    do:
      send(view.pid, {:notification, :foreman_events, Jason.encode!(%{type: :sessions_changed})})

  test "after Send the list has one row per target with its state and dot", %{
    conn: conn,
    rows: rows
  } do
    view = send_note(conn)

    assert has_element?(view, row(rows["coord-idle"].id) <> "[data-state='sent']", "Sent")

    assert has_element?(
             view,
             row(rows["coord-busy"].id) <> "[data-state='waiting']",
             "Waiting to send (working)"
           )

    assert has_element?(
             view,
             row(rows["coord-ended"].id) <> "[data-state='ended']",
             "Not sent: ended"
           )

    for {name, row} <- rows do
      assert has_element?(view, row(row.id), name)
      assert has_element?(view, row(row.id) <> " .bb-session-dot")
    end

    assert has_element?(view, row(rows["coord-idle"].id) <> " .bb-session-dot.bg-success")
    assert has_element?(view, row(rows["coord-busy"].id) <> " .bb-session-dot.bg-info")
    assert has_element?(view, row(rows["coord-idle"].id) <> " time")
    refute has_element?(view, "#note-result")
  end

  test "a waiting row turns Sent when the coordinator becomes idle, the other expires after 10 min",
       %{conn: conn, rows: rows, tmux: tmux} do
    view = send_note(conn)
    assert_receive {:keys, [_, _, _, "send-keys", "-t", "%1", "Enter"]}

    rows["coord-busy"] |> Ecto.Changeset.change(state: "idle") |> Repo.update!()
    QueuedNotes.run(Keyword.put(tmux, :now, DateTime.add(DateTime.utc_now(), 120, :second)))
    assert_receive {:keys, [_, _, _, "send-keys", "-t", "%2", "Enter"]}

    QueuedNotes.run(Keyword.put(tmux, :now, DateTime.add(DateTime.utc_now(), 601, :second)))
    refresh(view)

    assert has_element?(view, row(rows["coord-busy"].id) <> "[data-state='sent']", "Sent")

    assert has_element?(
             view,
             row(rows["coord-late"].id) <> "[data-state='expired']",
             "Not sent: still busy after 10 min"
           )

    assert has_element?(view, row(rows["coord-late"].id) <> " .bb-session-dot.bg-warning")
    refute_receive {:keys, [_, _, _, "send-keys", "-t", "%3" | _]}
  end

  test "the list stays after a reload: the page address holds the note's messages", %{
    conn: conn,
    rows: rows
  } do
    view = send_note(conn)
    path = assert_patch(view)
    assert path =~ ~r{^/sessions\?note=\d+(%2C\d+)+$}

    {:ok, reloaded, _} = live(conn, path)
    assert has_element?(reloaded, "#note-results-text", "Check reports")
    assert has_element?(reloaded, row(rows["coord-idle"].id) <> "[data-state='sent']")
    assert has_element?(reloaded, row(rows["coord-busy"].id) <> "[data-state='waiting']")
    assert has_element?(reloaded, row(rows["coord-ended"].id) <> "[data-state='ended']")

    {:ok, other, _} = live(conn, "/sessions?note=x,-1")
    refute has_element?(other, "#note-results")
  end

  test "Send that queued the note clears the box, so a second click cannot send it again", %{
    conn: conn
  } do
    {:ok, view, _} = live(conn, "/sessions")
    view |> element("#note-coordinators") |> render_click()
    view |> form("#coordinator-note-form") |> render_change(%{note: %{text: "Check reports"}})
    assert has_element?(view, "#note_text[value='Check reports']")

    view |> form("#coordinator-note-form", note: %{text: "Check reports"}) |> render_submit()
    assert has_element?(view, "#note-results")
    assert has_element?(view, "#note_text[value='']")
    assert Repo.aggregate(Foreman.QueuedNotes.Note, :count) == 4

    view |> form("#coordinator-note-form") |> render_submit()
    assert has_element?(view, "#sessions-result", "Enter a note to send.")
    assert Repo.aggregate(Foreman.QueuedNotes.Note, :count) == 4
  end

  test "Close patches back to /sessions and hides the list", %{conn: conn} do
    view = send_note(conn)
    assert_patch(view)

    assert has_element?(
             view,
             "#note-results-close[aria-label='Close note results'][title='Close note results']"
           )

    view |> element("#note-results-close") |> render_click()
    assert_patch(view, "/sessions")
    refute has_element?(view, "#note-results")
  end

  test "an empty note is refused and nothing is listed", %{conn: conn} do
    {:ok, view, _} = live(conn, "/sessions")
    view |> element("#note-coordinators") |> render_click()
    view |> form("#coordinator-note-form", note: %{text: " "}) |> render_submit()
    assert has_element?(view, "#sessions-result", "Enter a note to send.")
    refute has_element?(view, "#note-results")
  end
end
