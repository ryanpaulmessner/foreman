defmodule Foreman.LockedReplyTest do
  use ExUnit.Case, async: false

  for kind <- [:reply, :option] do
    test "#{kind} keeps its prompt check inside the shared pane lock" do
      check_lock(unquote(kind))
    end
  end

  defp check_lock(kind) do
    owner = self()
    supervisor = start_supervised!(Task.Supervisor)
    session = %{project: "sample", ticket: "ticket", window: "@1", session_id: "identity"}
    question = %{"question" => "Which?", "options" => ["One", "Two"], "multi" => false}

    screen =
      if kind == :reply,
        do: "───\n❯\n───",
        else: "───\nWhich?\n❯ 1. One\n  2. Two\n  3. Type something.\n───\nEnter to select"

    run = fn "tmux", args, _ ->
      cond do
        "list-windows" in args ->
          {"sample\tticket\t@1\trunning\t0\tidentity\n", 0}

        "display-message" in args ->
          {"identity %1", 0}

        "capture-pane" in args ->
          send(owner, :read_prompt)
          {screen, 0}

        "send-keys" in args ->
          send(owner, {:key, List.last(args)})
          {"", 0}
      end
    end

    holder =
      Task.Supervisor.async_nolink(supervisor, fn ->
        Foreman.PaneTyper.with_lock("scratch", "%1", fn ->
          send(owner, :held)
          receive do: (:release -> :ok)
        end)
      end)

    assert_receive :held

    caller =
      Task.Supervisor.async_nolink(supervisor, fn ->
        send(owner, :started)
        opts = [runner: run, socket: "scratch", key_delay: 0]

        if kind == :reply,
          do: Foreman.SessionTmux.reply_session(session, "hello", opts),
          else: Foreman.SessionTmux.answer_session(session, question, {:option, 0}, opts)
      end)

    assert_receive :started
    refute_receive :read_prompt
    refute_receive {:key, _}
    send(holder.pid, :release)
    assert Task.await(holder) == :ok
    assert Task.await(caller) == :ok
    assert_receive :read_prompt
    expected = if kind == :reply, do: "hello", else: "1"
    assert_receive {:key, ^expected}
    if kind == :reply, do: assert_receive({:key, "Enter"})
    refute_receive {:key, _}
  end
end
