defmodule Foreman.GuardedDeliveryTest do
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures

  test "Send message leaves mixed text without Enter" do
    row = idle_session()
    source = Foreman.RequestSource.source(row)
    opts = script([box(""), box("hello draft")])
    assert Foreman.SessionTmux.reply_source(source, "hello", opts) == {:error, :tmux_unavailable}
    assert_receive {:keys, args}
    assert List.last(args) == "hello"
    refute_receive {:keys, _}
  end

  test "registered-session notes and the close-out nag path read back before Enter" do
    row = idle_session()
    opts = script([box(""), box("other text")])
    assert Foreman.CoordinatorNote.send_to(row.name, "hello", opts) == {:error, :tmux_unavailable}
    assert_receive {:keys, args}
    assert List.last(args) == "[foreman note from board] hello"
    refute_receive {:keys, _}
  end

  test "card Ask through an external card reads back before Enter" do
    row = idle_session()

    request =
      %Foreman.Requests.Request{
        repo_key: "foreman",
        bead_id: "fm-jsa.2",
        kind: "decision",
        state: "pending",
        actor: "pi",
        session: row.name,
        facts: %{"target" => "external", "window" => "@1", "pane" => "%1", "pid" => "123"}
      }
      |> Repo.insert!()
      |> asked_by(row)

    opts = script([box(""), box(""), box("other typing")])
    assert {:ok, note} = Foreman.CardMessages.ask(request.id, "hello")
    Foreman.QueuedNotes.run(opts)
    assert Foreman.QueuedNotes.get(note.id).state == "not_entered"
    assert_receive {:keys, args}
    assert List.last(args) == "[card question #{request.id}] hello"
    refute_receive {:keys, _}
    assert Foreman.CardMessages.list(request.id) == []
  end

  test "queue preflight accepts an idle Claude suggestion as an empty typed buffer" do
    row = idle_session() |> Ecto.Changeset.change(harness: "claude") |> Repo.update!()
    suggestion = File.read!("test/fixtures/prompt_boxes/claude-suggestion-ansi.txt")

    assert Foreman.SessionTmux.prompt_ready(
             Foreman.RequestSource.source(row),
             script([suggestion])
           ) == :ok

    refute_receive {:keys, _}
  end

  test "a Pi target whose process changed is refused before any key" do
    source = idle_session() |> Foreman.RequestSource.source()
    opts = script([box(""), box("hello")])
    base = opts[:runner]

    run = fn executable, args, options ->
      if "display-message" in args,
        do: {"zsh\t/bin/zsh", 0},
        else: base.(executable, args, options)
    end

    assert Foreman.SessionTmux.reply_source(source, "hello", Keyword.put(opts, :runner, run)) ==
             {:error, :prompt_busy}

    refute_receive {:keys, _}
  end

  test "the queue does not claim while another board caller holds the pane typing lock" do
    row = idle_session()
    {:ok, note} = Foreman.QueuedNotes.enqueue(row, nil, "message", "hello", :default)
    parent = self()
    supervisor = start_supervised!(Task.Supervisor)

    holder =
      Task.Supervisor.async_nolink(supervisor, fn ->
        Foreman.PaneTyper.with_lock("queue-lock-test", "%1", fn ->
          send(parent, :holding)

          receive do
            :release -> :ok
          end
        end)
      end)

    assert_receive :holding
    opts = script([box(""), box(""), box("hello")]) |> Keyword.put(:socket, "queue-lock-test")

    lock = fn source, claim, options ->
      send(parent, :claim_attempt)
      Foreman.SessionTmux.with_source_lock(source, claim, options)
    end

    task =
      Task.Supervisor.async_nolink(supervisor, fn ->
        Foreman.QueuedNotes.run(Keyword.put(opts, :claim_lock, lock))
      end)

    assert_receive :claim_attempt
    refute_receive {:keys, _}
    assert Foreman.QueuedNotes.get(note.id).state == "waiting"
    send(holder.pid, :release)
    Task.await(holder)
    Task.await(task)
    assert Foreman.QueuedNotes.get(note.id).state == "entered"
  end

  test "a source whose session moved panes is refused before any key" do
    row = idle_session()
    source = Foreman.RequestSource.source(row)
    row |> Ecto.Changeset.change(pane_id: "%2") |> Repo.update!()

    assert Foreman.SessionTmux.type_source(source, "hello", script([box(""), box("hello")])) ==
             :refused

    refute_receive {:keys, _}
  end

  test "a working lifecycle with an empty Pi box is refused" do
    row = idle_session()
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)

    assert Foreman.SessionTmux.reply_source(
             Foreman.RequestSource.source(row),
             "hello",
             script([box("")])
           ) == {:error, :prompt_busy}

    refute_receive {:keys, _}
  end

  test "a lifecycle that starts working after typing prevents Enter" do
    row = idle_session()
    opts = script([box(""), box("hello")])
    base = opts[:runner]

    run = fn executable, args, options ->
      result = base.(executable, args, options)
      if "-l" in args, do: Foreman.AgentSessions.fire(row, :output_changed)
      result
    end

    assert Foreman.SessionTmux.reply_source(
             Foreman.RequestSource.source(row),
             "hello",
             Keyword.put(opts, :runner, run)
           ) == {:error, :tmux_unavailable}

    assert_receive {:keys, args}
    assert List.last(args) == "hello"
    refute_receive {:keys, _}
  end

  test "a relaunch note that was typed but not entered is never queued for a second attempt" do
    parent = idle_session()

    child =
      agent_session(name: "child", parent_id: parent.id, ticket: "fm-jsa.2", branch: "feat/test")
      |> Foreman.AgentSessions.end_session()

    assert Foreman.SessionResume.relaunch_build(child, script([box(""), box("mixed")])) ==
             {:error, {:coordinator, parent.name, :tmux_unavailable}}

    assert_receive {:keys, _}
    refute_receive {:keys, _}
    assert Foreman.QueuedNotes.open_relaunch(child.id) == nil
  end

  test "a queued note that was not entered is terminal, not retried" do
    parent = idle_session()

    {:ok, note} =
      Foreman.QueuedNotes.queue(%{
        kind: "relaunch",
        coordinator: parent,
        text: "hello",
        subject_id: parent.id
      })

    opts = script([box(""), box(""), box("mixed")])
    assert %{failed: 1} = Foreman.QueuedNotes.run(opts)
    assert_receive {:keys, args}
    assert List.last(args) == "hello"
    refute_receive {:keys, _}
    assert %{state: "not_entered"} = Repo.get!(Foreman.QueuedNotes.Note, note.id)
    assert %{failed: 0, sent: 0, waiting: 0} = Foreman.QueuedNotes.run(opts)
    refute_receive {:keys, _}
  end

  for kind <- [:message, :note, :broadcast, :ask] do
    test "#{kind} refuses a dialog before any key" do
      row = idle_session()
      opts = script(["permission dialog"])

      case unquote(kind) do
        :message ->
          assert Foreman.SessionTmux.reply_source(
                   Foreman.RequestSource.source(row),
                   "hello",
                   opts
                 ) == {:error, :prompt_busy}

        :note ->
          assert Foreman.CoordinatorNote.send_to(row.name, "hello", opts) ==
                   {:error, :prompt_busy}

        :broadcast ->
          assert {:ok, %{delivered: [], skipped: [%{reason: "prompt_busy"}]}} =
                   Foreman.CoordinatorNote.send("claude", "sender", "hello", opts)

        :ask ->
          request =
            %Foreman.Requests.Request{
              repo_key: "foreman",
              bead_id: "fm-jsa.2",
              kind: "decision",
              state: "pending",
              actor: "pi",
              session: row.name,
              facts: %{}
            }
            |> Repo.insert!()
            |> asked_by(row)

          assert {:ok, note} = Foreman.CardMessages.ask(request.id, "hello")
          Foreman.QueuedNotes.run(opts)
          assert Foreman.QueuedNotes.get(note.id).state == "waiting"
      end

      refute_receive {:keys, _}
    end
  end

  test "Send message to a session that waits on a question with options: no key until the box is empty" do
    row = idle_session()
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :asked)
    dialog = File.read!("test/fixtures/prompt_boxes/pi-question.txt")
    {:ok, note} = Foreman.SessionMessages.send(row, "hello")

    opts = script([dialog, box(""), box(""), box("hello")])
    Foreman.QueuedNotes.run(opts)
    refute_receive {:keys, _}
    assert Foreman.QueuedNotes.get(note.id).state == "waiting"

    Foreman.QueuedNotes.run(opts)
    assert_receive {:keys, args}
    assert List.last(args) == "hello"
    assert_receive {:keys, [_, _, _, "send-keys", "-t", "%1", "Enter"]}
    assert Foreman.QueuedNotes.get(note.id).state == "entered"
  end

  defp idle_session do
    row =
      agent_session(name: "coordinator", kind: "epic_coordinator", pane_id: "%1", harness: "pi")

    {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :quiet)
    row
  end

  defp script(screens) do
    owner = self()
    state = start_supervised!({Agent, fn -> screens end})

    runner = fn "tmux", args, _ ->
      cond do
        "list-panes" in args ->
          if String.contains?(List.last(args), "pane_pid"),
            do: {"session\tcoordinator\t@1\t%1\t123\t1\n", 0},
            else: {"%1\t@1\tsession\tcoordinator\t1\n", 0}

        "display-message" in args ->
          {"node\tpi --name coordinator", 0}

        "capture-pane" in args ->
          Agent.get_and_update(state, fn [head | tail] ->
            {{head, 0}, if(tail == [], do: [head], else: tail)}
          end)

        "send-keys" in args ->
          send(owner, {:keys, args})
          {"", 0}
      end
    end

    [runner: runner, key_delay: 0, chunk_delay: 0]
  end

  defp box(text), do: "───\n#{text}\n───\nfooter"
end
