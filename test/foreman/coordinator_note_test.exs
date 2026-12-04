defmodule Foreman.CoordinatorNoteTest do
  use Foreman.DataCase, async: false
  import Mimic
  setup :set_mimic_global
  import Ecto.Query

  test "note CLI is a transient coordinator command, not a local ticket note" do
    args = ["note", "--all-coordinators", "Use a test partition", "--json"]
    refute Foreman.TicketCLI.command?(args)
    assert {:ok, %{request: r}} = Foreman.CLI.parse(args, actor: "claude", session: "coord")
    assert r["action"] == "coordinator_note"
    assert r["text"] == "Use a test partition"
    assert r["transient"] == true
    assert r["actor"] == "claude"
    assert Foreman.TicketCLI.command?(["note", "s-1", "A ticket note"])
  end

  test "server refuses non-coordinators and invalid text before any delivery" do
    for actor <- ["pi", "user", nil] do
      assert {422, %{error: "coordinator_only"}} =
               Foreman.AgentCommands.execute(%{
                 "action" => "coordinator_note",
                 "actor" => actor,
                 "session" => "coord",
                 "text" => "Note"
               })
    end

    for text <- [nil, "", String.duplicate("a", 2000), "bad\0text"] do
      assert {422, %{error: "invalid_note"}} =
               Foreman.AgentCommands.execute(%{
                 "action" => "coordinator_note",
                 "actor" => "claude",
                 "session" => "coord",
                 "text" => text
               })
    end
  end

  @tag :tmp_dir
  test "command delivers through an isolated tmux server and a receipt prevents replay", %{
    tmp_dir: dir
  } do
    socket = Foreman.TestTmux.socket("fm-note")
    old = Application.get_env(:foreman, :external_tmux_socket)
    old_queue = Application.get_env(:foreman, :session_controls_tmux)
    Application.put_env(:foreman, :external_tmux_socket, socket)
    # The command's queue check uses the real tmux runner, on the isolated socket.
    Application.put_env(:foreman, :session_controls_tmux, [])

    on_exit(fn ->
      Application.put_env(:foreman, :session_controls_tmux, old_queue)

      if old,
        do: Application.put_env(:foreman, :external_tmux_socket, old),
        else: Application.delete_env(:foreman, :external_tmux_socket)
    end)

    script = Path.join(dir, "prompt.sh")
    output = Path.join(dir, "received")

    File.write!(
      script,
      "exec python3 #{Path.expand("test/fixtures/prompt_boxes/echo_editor.py")} '#{output}' #{socket} ready received\n"
    )

    {pane, 0} =
      System.cmd(
        "tmux",
        [
          "-L",
          socket,
          "-f",
          "/dev/null",
          "new-session",
          "-d",
          "-P",
          "-F",
          "\#{pane_id}",
          "sh #{script}"
        ],
        env: [{"SHELL", "/bin/sh"}]
      )

    {_, 0} = System.cmd("tmux", ["-L", socket, "wait-for", "ready"])

    {:ok, _} =
      Foreman.SessionRegistry.register(%{
        "name" => "coord",
        "pane" => String.trim(pane),
        "workdir" => dir,
        "harness" => "claude"
      })

    idle_rows()

    command = %{
      "action" => "coordinator_note",
      "actor" => "claude",
      "session" => "source",
      "text" => "Use MIX_TEST_PARTITION",
      "request_id" => Ecto.UUID.generate()
    }

    assert {200, %{delivered: [%{name: "coord"}], skipped: []}} =
             Foreman.AgentCommands.execute(command)

    {_, 0} = System.cmd("tmux", ["-L", socket, "wait-for", "received"])
    assert File.read!(output) == "[foreman note from source] Use MIX_TEST_PARTITION"

    assert {200, %{"delivered" => [%{"name" => "coord"}], "skipped" => []}} =
             Foreman.AgentCommands.execute(command)

    assert Repo.aggregate(
             from(n in Foreman.QueuedNotes.Note, where: n.kind == "note_to_all"),
             :count
           ) ==
             1
  end

  test "Pi coordinators receive notes only at an empty idle editor; the others wait" do
    for n <- 1..6 do
      {:ok, _} =
        Foreman.SessionRegistry.register(%{
          "name" => "pi-#{n}",
          "pane" => "%#{n}",
          "workdir" => "/tmp",
          "harness" => "pi"
        })
    end

    parent = self()

    runner = fn "tmux", args, _ ->
      case Enum.drop(args, 3) do
        ["list-panes" | _] ->
          {Enum.map_join(1..6, "\n", &"%#{&1}\t@#{&1}\tsession\tcoord\t1"), 0}

        ["display-message" | _] ->
          {"node\tpi --name coord", 0}

        ["capture-pane", "-p", "-J", "-t", "%5"] ->
          {"── ⠋ Working ─────\n\n────────\nfooter", 0}

        ["capture-pane", "-p", "-J", "-t", "%6"] ->
          {"────────\ndraft\n────────\nfooter", 0}

        ["capture-pane" | _] ->
          {"────────\n\n────────\nfooter", 0}

        ["send-keys", "-t", pane, "-l", "--", text] ->
          send(parent, {:typed, pane, text})
          {"", 0}

        ["send-keys", "-t", pane, "Enter"] ->
          send(parent, {:enter, pane})
          {"", 0}
      end
    end

    idle_rows()

    assert {:ok, result} =
             Foreman.CoordinatorNote.send("claude", "source", "Note",
               runner: Foreman.TestPromptBox.wrap(runner),
               key_delay: 0
             )

    assert Enum.map(result.delivered, & &1.name) == ~w(pi-1 pi-2 pi-3 pi-4)
    assert Enum.map(result.waiting, & &1.name) == ~w(pi-5 pi-6)
    assert result.skipped == []

    for n <- 1..4 do
      pane = "%#{n}"
      assert_receive {:typed, ^pane, "[foreman note from source] Note"}
      assert_receive {:enter, ^pane}
    end

    refute_receive {:typed, _, _}
  end

  test "broadcast reaches idle coordinators once; busy and missing panes wait, ended are listed" do
    for {name, pane} <- [
          {"idle", "%1"},
          {"busy", "%2"},
          {"ended", "%3"},
          {"gone", "%4"},
          {"alias", "%1"}
        ] do
      {:ok, _} =
        Foreman.SessionRegistry.register(%{
          "name" => name,
          "pane" => pane,
          "workdir" => "/tmp",
          "harness" => "claude"
        })
    end

    Repo.update_all(from(s in Foreman.AgentSession, where: s.pane_id == "%3"),
      set: [ended_at: DateTime.utc_now(), state: "ended"]
    )

    parent = self()

    runner = fn "tmux", args, _ ->
      case Enum.drop(args, 3) do
        ["list-panes" | _] ->
          {"%1\t@1\tsession\tidle\t1\n%2\t@2\tsession\tbusy\t1\n%3\t@3\tsession\tended\t1\n", 0}

        ["capture-pane", "-p", "-J", "-t", "%1"] ->
          {"───\n❯\n───", 0}

        ["capture-pane", "-p", "-J", "-t", "%2"] ->
          {"───\n❯\n───\nesc to interrupt", 0}

        ["send-keys", "-t", pane, "-l", "--", text] ->
          send(parent, {:typed, pane, text})
          {"", 0}

        ["send-keys", "-t", pane, "Enter"] ->
          send(parent, {:enter, pane})
          {"", 0}
      end
    end

    idle_rows()

    assert {:ok, result} =
             Foreman.CoordinatorNote.send("claude", "source", "Use a test partition",
               runner: Foreman.TestPromptBox.wrap(runner),
               key_delay: 0
             )

    assert Enum.map(result.delivered, & &1.name) == ["idle"]
    assert Enum.sort(Enum.map(result.waiting, & &1.name)) == ~w(busy gone)

    assert Enum.sort(Enum.map(result.skipped, & &1.reason)) ==
             ~w(already_delivered session_ended)

    assert typed_text("%1") == "[foreman note from source] Use a test partition"
    assert_receive {:enter, "%1"}
    refute_receive {:typed, _, _}
    refute_receive {:enter, _}
  end

  test "a board note reaches only the named coordinator, or says why it cannot" do
    for {name, pane} <- [{"owner", "%1"}, {"other", "%2"}, {"gone", "%3"}] do
      {:ok, _} =
        Foreman.SessionRegistry.register(%{
          "name" => name,
          "pane" => pane,
          "workdir" => "/tmp",
          "harness" => "claude"
        })
    end

    Repo.update_all(from(s in Foreman.AgentSession, where: s.pane_id == "%3"),
      set: [ended_at: DateTime.utc_now(), state: "ended"]
    )

    parent = self()

    runner = fn "tmux", args, _ ->
      case Enum.drop(args, 3) do
        ["list-panes" | _] ->
          {"%1\t@1\tsession\towner\t1\n%2\t@2\tsession\tother\t1\n", 0}

        ["capture-pane", "-p", "-J", "-t", _] ->
          {"───\n❯\n───", 0}

        ["send-keys", "-t", pane, "-l", "--", text] ->
          send(parent, {:typed, pane, text}) && {"", 0}

        ["send-keys", "-t", _, "Enter"] ->
          {"", 0}
      end
    end

    idle_rows()

    assert :ok =
             Foreman.CoordinatorNote.send_to("owner", "Review s-1",
               runner: Foreman.TestPromptBox.wrap(runner),
               key_delay: 0
             )

    assert typed_text("%1") == "[foreman note from board] Review s-1"
    refute_receive {:typed, _, _}

    assert {:error, :session_ended} =
             Foreman.CoordinatorNote.send_to("gone", "x", runner: runner, key_delay: 0)

    assert {:error, :not_registered} =
             Foreman.CoordinatorNote.send_to("nobody", "x", runner: runner, key_delay: 0)
  end

  defp typed_text(pane) do
    receive do
      {:typed, ^pane, text} -> text <> typed_text(pane)
    after
      0 -> ""
    end
  end

  defp idle_rows do
    Repo.update_all(from(s in Foreman.AgentSession, where: is_nil(s.ended_at)),
      set: [state: "idle"]
    )

    Repo.update_all(from(s in Foreman.AgentSession, where: s.name in ["busy", "pi-5"]),
      set: [state: "working"]
    )
  end

  test "notes are looked up by session row: the live pane, or a board coordinator's window" do
    for pane <- ["%1", "%2"] do
      {:ok, _} =
        Foreman.SessionRegistry.register(%{
          "name" => "owner",
          "pane" => pane,
          "workdir" => "/tmp",
          "harness" => "claude"
        })
    end

    planning =
      Repo.insert!(%Foreman.PlanningSession{
        project: "sample",
        ticket: "s-9",
        window: "@12",
        workdir: "/tmp",
        state: :running,
        launched_at: DateTime.utc_now()
      })

    Foreman.AgentSessions.sync_planning(planning)
    parent = self()

    Mimic.stub(Foreman.SessionTmux, :reply_source, fn source, text, _ ->
      send(parent, {:note, source, text})
      :ok
    end)

    Mimic.stub(Foreman.SessionTmux, :prompt_ready, fn _, _ -> :ok end)
    Mimic.stub(Foreman.SessionTmux, :with_source_lock, fn _, fun, _ -> fun.() end)

    Mimic.stub(Foreman.SessionTmux, :type_source, fn source, text, _ ->
      send(parent, {:queued, source, text})
      :entered
    end)

    assert :ok = Foreman.CoordinatorNote.send_to("owner", "Review s-1")
    assert_receive {:note, %{server: :default, target: "%2", harness: "claude"}, _}

    assert :ok = Foreman.CoordinatorNote.send_to("s-9", "Review s-9")
    assert_receive {:note, %{server: :board, target: "@12", harness: "claude"}, text}
    assert text =~ "Review s-9"

    # A build known only from its dispatch was never a broadcast recipient.
    Foreman.AgentSessionFixtures.agent_session(name: "dispatch-only", pane_id: "%30")

    # The broadcast reaches the live pane once; the moved name's old pane is not a recipient.
    idle_rows()

    assert {:ok,
            %{delivered: [%{name: "owner", pane: "%2"}, %{name: "s-9", pane: "@12"}], skipped: []}} =
             Foreman.CoordinatorNote.send("claude", "source", "Note")

    assert_receive {:queued, %{server: :default, target: "%2"}, "[foreman note from source] Note"}
    assert_receive {:queued, %{server: :board, target: "@12"}, _}
    refute_receive {:queued, _, _}
  end
end
