defmodule Foreman.PaneTyperTest do
  use ExUnit.Case, async: false
  alias Foreman.PaneTyper

  test "enters the typed text only after reading it back" do
    run = runner([box(""), box("hello")])
    assert PaneTyper.type("scratch", "%1", "pi", "hello", run, key_delay: 0) == :entered
    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "hello"]}
    assert_receive {:keys, ["send-keys", "-t", "%1", "Enter"]}
    refute_receive {:keys, _}
  end

  test "a failed text command is failed while typing, never safe to retry" do
    run = fn
      ["capture-pane" | _] -> {:ok, box("")}
      ["send-keys" | _] -> {:error, :tmux_unavailable}
    end

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run) == :failed_while_typing
  end

  test "other typing before Enter is left untouched" do
    run = runner([box(""), box("hello Ryan's draft")])
    assert PaneTyper.type("scratch", "%1", "pi", "hello", run, key_delay: 0) == :not_entered
    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "hello"]}
    refute_receive {:keys, _}
  end

  test "an unreadable read-back gets no Enter" do
    run = runner([box(""), "permission dialog"])
    assert PaneTyper.type("scratch", "%1", "pi", "hello", run, key_delay: 0) == :not_entered
    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "hello"]}
    refute_receive {:keys, _}
  end

  test "a draft is refused before any key" do
    run = runner([box("Ryan's draft")])
    assert PaneTyper.type("scratch", "%1", "pi", "hello", run) == :refused
    refute_receive {:keys, _}
  end

  test "a dialog is refused before any key" do
    run = runner(["permission dialog"])
    assert PaneTyper.type("scratch", "%1", "pi", "hello", run) == :refused
    refute_receive {:keys, _}
  end

  test "idle is checked before typing" do
    run = runner([box(""), box("hello")])

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run,
             idle?: fn -> false end,
             key_delay: 0
           ) == :refused

    refute_receive {:keys, _}
  end

  test "idle is checked again before Enter" do
    run = runner([box(""), box("hello")])
    state = start_supervised!({Agent, fn -> [true, false] end}, id: :idle)
    check = fn -> Agent.get_and_update(state, fn [value | rest] -> {value, rest} end) end

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run, idle?: check, key_delay: 0) ==
             :not_entered

    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "hello"]}
    refute_receive {:keys, _}
  end

  test "two processes type into one pane in order, never mixed" do
    owner = self()
    supervisor = start_supervised!(Task.Supervisor)
    editor = start_supervised!({Agent, fn -> "" end})

    run = fn
      ["capture-pane" | _] ->
        send(owner, {:capture, self()})
        receive do: (:read -> :ok)
        {:ok, box(Agent.get(editor, & &1))}

      ["send-keys", "-t", "%1", "-l", "--", text] ->
        Agent.update(editor, &(&1 <> text))
        send(owner, {:typed, text})
        {:ok, ""}

      ["send-keys", "-t", "%1", "Enter"] ->
        send(owner, {:entered, Agent.get_and_update(editor, &{&1, ""})})
        {:ok, ""}
    end

    first =
      Task.Supervisor.async_nolink(supervisor, fn ->
        PaneTyper.type("scratch", "%1", "pi", "first", run, key_delay: 0)
      end)

    assert_receive {:capture, first_pid}

    second =
      Task.Supervisor.async_nolink(supervisor, fn ->
        send(owner, :second_started)
        PaneTyper.type("scratch", "%1", "pi", "second", run, key_delay: 0)
      end)

    assert_receive :second_started
    refute_receive {:capture, _}
    send(first_pid, :read)
    assert_receive {:typed, "first"}
    assert_receive {:capture, ^first_pid}
    send(first_pid, :read)
    assert_receive {:entered, "first"}
    assert Task.await(first) == :entered
    assert_receive {:capture, second_pid}, 1000
    send(second_pid, :read)
    assert_receive {:typed, "second"}
    assert_receive {:capture, ^second_pid}
    send(second_pid, :read)
    assert_receive {:entered, "second"}
    assert Task.await(second) == :entered
  end

  test "empty text cannot press Enter on an empty or suggested box" do
    run = runner([box(""), box("")])
    assert PaneTyper.type("scratch", "%1", "pi", "", run, key_delay: 0) == :refused
    refute_receive {:keys, _}
  end

  test "Claude long text uses small literal chunks to avoid collapsed pastes" do
    text = File.read!("test/fixtures/prompt_boxes/long-draft.txt")
    empty = File.read!("test/fixtures/prompt_boxes/claude-empty-ansi.txt")
    full = File.read!("test/fixtures/prompt_boxes/claude-long-ansi.txt")
    base = runner([empty, full])

    run = fn args ->
      if hd(args) == "capture-pane", do: assert("-e" in args)
      base.(args)
    end

    assert PaneTyper.type("scratch", "%1", "claude", text, run, key_delay: 0, chunk_delay: 0) ==
             :entered

    chunks =
      for _ <- 1..95 do
        assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", chunk]}
        assert String.length(chunk) <= 20
        chunk
      end

    assert Enum.join(chunks) == text
    assert_receive {:keys, ["send-keys", "-t", "%1", "Enter"]}
    refute_receive {:keys, _}
  end

  test "a runner exception after the first key is terminal" do
    run = fn
      ["capture-pane" | _] -> {:ok, box("")}
      ["send-keys" | _] -> raise ErlangError, original: :enoent
    end

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run) == :failed_while_typing
  end

  test "typing replaces a Claude suggestion before Enter" do
    suggestion = File.read!("test/fixtures/prompt_boxes/claude-suggestion-ansi.txt")
    replacement = File.read!("test/fixtures/prompt_boxes/claude-suggestion-prefix-ansi.txt")
    run = runner([suggestion, replacement])
    assert PaneTyper.type("scratch", "%1", "claude", "go ahead", run, key_delay: 0) == :entered
    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "go ahead"]}
    assert_receive {:keys, ["send-keys", "-t", "%1", "Enter"]}
  end

  test "a suggestion-only read-back never gets Enter" do
    suggestion = File.read!("test/fixtures/prompt_boxes/claude-suggestion-ansi.txt")
    run = runner([suggestion, suggestion])

    assert PaneTyper.type("scratch", "%1", "claude", "go ahead", run, key_delay: 0) ==
             :not_entered

    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "go ahead"]}
    refute_receive {:keys, _}
  end

  test "invalid text is refused without touching tmux" do
    for text <- [nil, "\n", "line\nline", "\e[3~", String.duplicate("a", 2001), <<255>>] do
      assert PaneTyper.type("scratch", "%1", "pi", text, fn _ -> flunk("tmux called") end) ==
               :refused
    end
  end

  test "Enter failure is terminal and the line is typed once" do
    base = runner([box(""), box("hello")])

    run = fn args ->
      result = base.(args)
      if List.last(args) == "Enter", do: {:error, :tmux_unavailable}, else: result
    end

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run, key_delay: 0) ==
             :failed_while_typing

    assert_receive {:keys, ["send-keys", "-t", "%1", "-l", "--", "hello"]}
    assert_receive {:keys, ["send-keys", "-t", "%1", "Enter"]}
    refute_receive {:keys, _}
  end

  test "other panes and servers do not share the lock" do
    owner = self()
    supervisor = start_supervised!(Task.Supervisor)

    holder =
      Task.Supervisor.async_nolink(supervisor, fn ->
        PaneTyper.with_lock("scratch", "%1", fn ->
          send(owner, :locked)
          receive do: (:release -> :ok)
        end)
      end)

    assert_receive :locked
    assert PaneTyper.with_lock("scratch", "%2", fn -> :other_pane end) == :other_pane
    assert PaneTyper.with_lock("other", "%1", fn -> :other_server end) == :other_server
    send(holder.pid, :release)
    assert Task.await(holder) == :ok
  end

  test "owner death releases the lock without replaying its function" do
    owner = self()
    supervisor = start_supervised!(Task.Supervisor)

    {:ok, pid} =
      Task.Supervisor.start_child(supervisor, fn ->
        PaneTyper.with_lock("scratch", "%1", fn ->
          send(owner, :locked)
          receive do: (:release -> :ok)
        end)
      end)

    assert_receive :locked
    ref = Process.monitor(pid)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}
    assert PaneTyper.with_lock("scratch", "%1", fn -> :released end) == :released
    refute_receive :locked
  end

  test "legacy callers never mistake a typed-but-not-entered line for a retryable busy prompt" do
    assert PaneTyper.legacy_result(:refused) == {:error, :prompt_busy}
    assert PaneTyper.legacy_result(:not_entered) == {:error, :tmux_unavailable}

    assert PaneTyper.legacy_result(:not_entered, tag_typing: true) ==
             {:error, {:typing, :tmux_unavailable}}

    assert PaneTyper.legacy_result(:failed_while_typing, tag_typing: true) ==
             {:error, {:typing, :tmux_unavailable}}
  end

  test "caller identity checks run inside the lock before the empty-box read" do
    owner = self()

    run = fn _ ->
      send(owner, :tmux_called)
      {:ok, box("")}
    end

    assert PaneTyper.type("scratch", "%1", "pi", "hello", run,
             before_type: fn -> {:error, :changed} end
           ) == :refused

    refute_receive :tmux_called
  end

  defp box(text), do: "───\n#{text}\n───\nfooter"

  defp runner(screens) do
    owner = self()
    agent = start_supervised!({Agent, fn -> screens end})

    fn
      ["capture-pane" | _] ->
        Agent.get_and_update(agent, fn [screen | rest] ->
          {{:ok, screen}, if(rest == [], do: [screen], else: rest)}
        end)

      ["send-keys" | _] = args ->
        send(owner, {:keys, args})
        {:ok, ""}
    end
  end
end
