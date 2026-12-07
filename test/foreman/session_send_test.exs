defmodule Foreman.SessionSendTest do
  @moduledoc "fm-jsa.7: the board side of `foreman send` (endpoint, permissions, queue)."
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentCommands, QueuedNotes, Repo, SessionSends}
  alias Foreman.QueuedNotes.Note

  @now ~U[2026-12-03 12:00:00.000000Z]

  setup do
    coordinator =
      agent_session(name: "coord", kind: "epic_coordinator", harness: "claude", pane_id: "%1")

    other =
      agent_session(name: "coord-2", kind: "epic_coordinator", harness: "claude", pane_id: "%2")

    build =
      agent_session(name: "build-a", kind: "build", parent_id: coordinator.id, pane_id: "%3")

    stranger = agent_session(name: "build-b", kind: "build", parent_id: other.id, pane_id: "%4")
    %{coordinator: coordinator, other: other, build: build, stranger: stranger}
  end

  defp send_cmd(from, to, text, extra \\ %{}) do
    Map.merge(
      %{
        "action" => "send",
        "request_id" => Ecto.UUID.generate(),
        "actor" => "claude",
        "session" => from,
        "target" => to,
        "text" => text
      },
      extra
    )
    |> AgentCommands.execute()
  end

  defp idle(row, at \\ @now),
    do: row |> Ecto.Changeset.change(state: "idle", state_at: at) |> Repo.update!()

  defp queue_opts(at, type),
    do: [
      now: at,
      ready: fn _, _ -> :ok end,
      type: type,
      claim_lock: fn _, claim, _ -> claim.() end
    ]

  describe "who may send" do
    test "a coordinator sends to its build; the text starts with the tag", %{build: build} do
      assert {200, body} = send_cmd("coord", "build-a", "Fix finding 2, then report.")
      note = QueuedNotes.get(body.note_id)

      assert note.kind == "cli_send"
      assert note.state == "waiting"
      assert note.coordinator_id == build.id

      assert note.text ==
               ~s([foreman from coord; reply with: foreman send coord "<text>"] Fix finding 2, then report.)

      assert body.target == "build-a"
      assert DateTime.diff(note.hold_until, note.inserted_at) == 60
    end

    test "a coordinator sends to another coordinator" do
      assert {200, _} = send_cmd("coord", "coord-2", "hello")
    end

    test "a build sends to its own coordinator" do
      assert {200, body} = send_cmd("build-a", "coord", "done")
      assert QueuedNotes.get(body.note_id).text =~ "[foreman from build-a; reply with:"
    end

    test "other pairs are refused and nothing is queued" do
      for {from, to} <- [
            {"build-a", "build-b"},
            {"build-a", "coord-2"},
            {"coord", "build-b"},
            {"coord", "coord"}
          ] do
        assert {422, %{error: "not_allowed"}} = send_cmd(from, to, "hi"), "#{from} -> #{to}"
      end

      assert Repo.aggregate(Note, :count) == 0
    end

    test "the caller cannot name another sender: the board takes the session on its pane" do
      # build-a's pane, claiming to be coord: the name does not fit the pane.
      assert {422, %{error: "not_allowed"}} =
               send_cmd("coord", "build-b", "hi", %{"tmux_pane" => "%3"})
    end

    test "an unknown or ended sender is refused", %{coordinator: coordinator} do
      assert {422, %{error: "unknown_sender"}} = send_cmd("nobody", "build-a", "hi")
      Foreman.AgentSessions.end_session(coordinator)
      assert {422, %{error: "unknown_sender"}} = send_cmd("coord", "coord-2", "hi")
    end
  end

  describe "target and text" do
    test "an unknown target and an ended target are refused", %{other: other} do
      assert {422, %{error: "unknown_session"}} = send_cmd("coord", "ghost", "hi")
      Foreman.AgentSessions.end_session(other)
      assert {422, %{error: "session_ended"}} = send_cmd("coord", "coord-2", "hi")
      assert Repo.aggregate(Note, :count) == 0
    end

    test "with its tag the text is 1 to 2000 bytes" do
      room = 2_000 - byte_size(SessionSends.tag("coord")) - 1

      assert {200, body} = send_cmd("coord", "build-a", String.duplicate("a", room))
      assert byte_size(QueuedNotes.get(body.note_id).text) == 2_000

      assert {422, %{error: "invalid_text", message: message}} =
               send_cmd("coord", "build-a", String.duplicate("a", room + 1))

      assert message =~ "1 to #{room} bytes"
      assert {422, %{error: "invalid_text"}} = send_cmd("coord", "build-a", "  \n ")
      assert {422, %{error: "invalid_text"}} = send_cmd("coord", "build-a", nil)
    end

    test "line breaks become spaces; the message is one line" do
      assert {200, body} = send_cmd("coord", "build-a", "one\ntwo")
      assert QueuedNotes.get(body.note_id).text =~ ~r/"<text>"\] one two\z/
    end

    test "--timeout sets the hold; out of range is refused" do
      assert {200, body} = send_cmd("coord", "build-a", "hi", %{"timeout" => 5})
      note = QueuedNotes.get(body.note_id)
      assert DateTime.diff(note.hold_until, note.inserted_at) == 5

      for bad <- [0, -1, 3_601, "60"] do
        assert {422, %{error: "invalid_timeout"}} =
                 send_cmd("coord", "build-a", "hi", %{"timeout" => bad})
      end
    end

    test "the same request id is one message" do
      request = %{
        "action" => "send",
        "request_id" => Ecto.UUID.generate(),
        "session" => "coord",
        "target" => "build-a",
        "text" => "once"
      }

      assert {200, first} = AgentCommands.execute(request)
      assert {200, second} = AgentCommands.execute(request)
      assert first.note_id == (second[:note_id] || second["note_id"])
      assert Repo.aggregate(Note, :count) == 1
    end
  end

  describe "the queue" do
    test "an idle build gets the tagged text once and the result is sent, started",
         %{build: build} do
      idle(build)

      {:ok, body} =
        SessionSends.send(%{"session" => "coord", "target" => "build-a", "text" => "go"})

      test = self()

      type = fn _source, text, _ ->
        send(test, {:typed, text})
        :entered
      end

      QueuedNotes.run(queue_opts(@now, type))
      assert_receive {:typed, typed}
      assert typed =~ ~r/\A\[foreman from coord; reply with: foreman send coord "<text>"\] go\z/

      build
      |> Ecto.Changeset.change(state: "working", state_at: DateTime.add(@now, 2))
      |> Repo.update!()

      assert {:ok, %{state: "sent_started"}} =
               SessionSends.status(body.note_id, now: DateTime.add(@now, 3))

      QueuedNotes.run(queue_opts(DateTime.add(@now, 30), type))
      refute_receive {:typed, _}
    end

    test "a busy build past the timeout: expired, and nothing is typed later", %{build: build} do
      build
      |> Ecto.Changeset.change(state: "working", state_at: @now)
      |> Repo.update!()

      {:ok, body} =
        SessionSends.send(
          %{"session" => "coord", "target" => "build-a", "text" => "go", "timeout" => 5},
          now: @now
        )

      type = fn _, _, _ -> flunk("typed into a busy or expired session") end
      QueuedNotes.run(queue_opts(DateTime.add(@now, 2), type))

      assert {:ok, %{state: "waiting"}} =
               SessionSends.status(body.note_id, now: DateTime.add(@now, 4))

      assert {:ok, %{state: "expired"}} =
               SessionSends.status(body.note_id, now: DateTime.add(@now, 5))

      idle(build, DateTime.add(@now, 6))
      QueuedNotes.run(queue_opts(DateTime.add(@now, 7), type))
      assert QueuedNotes.get(body.note_id).state == "expired"
    end

    test "the build ends while the message waits: session ended", %{build: build} do
      build
      |> Ecto.Changeset.change(state: "working", state_at: @now)
      |> Repo.update!()

      {:ok, body} =
        SessionSends.send(%{"session" => "coord", "target" => "build-a", "text" => "go"})

      Foreman.AgentSessions.end_session(Repo.reload!(build))

      assert {:ok, %{state: "session_ended", target_state: "ended"}} =
               SessionSends.status(body.note_id)
    end

    test "status of an unknown id is not found" do
      assert {404, %{error: "not_found"}} =
               AgentCommands.execute(%{"action" => "send_status", "note_id" => 999_999})
    end
  end
end
