defmodule Foreman.SessionExplainTest do
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures

  test "unknown and ended names are refused without receipts" do
    row = agent_session(name: "ended-explain") |> Foreman.AgentSessions.end_session()
    before = Repo.aggregate("agent_receipts", :count)

    for name <- ["unknown", row.name, nil] do
      assert {422, %{error: :unknown_session}} =
               Foreman.AgentCommands.execute(%{"action" => "session_explain", "name" => name})
    end

    assert Repo.aggregate("agent_receipts", :count) == before
  end

  test "an unreadable pane does not change the last status" do
    row = agent_session(name: "unreadable-explain")
    Application.put_env(:foreman, :session_explain_tmux, runner: fn _, _, _ -> {"denied", 1} end)
    on_exit(fn -> Application.delete_env(:foreman, :session_explain_tmux) end)

    assert {422, %{error: :tmux_unavailable}} =
             Foreman.AgentCommands.execute(%{"action" => "session_explain", "name" => row.name})

    assert Repo.get!(Foreman.AgentSession, row.id) == row
  end

  test "live read returns stored evidence and the current rule region without writes" do
    row = agent_session(name: "explain-me", harness: "claude", pane_id: "%81")
    {:ok, row, _} = Foreman.AgentSessions.fire(row, :permission_prompt)

    row =
      row
      |> Ecto.Changeset.change(status_signal: "rule", status_rule: "bash_permission")
      |> Repo.update!()

    screen = File.read!("test/fixtures/session_status/bash_permission.txt")

    runner = fn "tmux", args, _ ->
      cond do
        "list-panes" in args ->
          {"%81\t@1\ttest\tbuild\t1\t\t\t10\t1\t20\t0,0\tClaude\tclaude\t100\n", 0}

        "capture-pane" in args ->
          {screen, 0}
      end
    end

    Application.put_env(:foreman, :session_explain_tmux, runner: runner)
    on_exit(fn -> Application.delete_env(:foreman, :session_explain_tmux) end)
    receipts = Repo.aggregate("agent_receipts", :count)

    assert {200, result} =
             Foreman.AgentCommands.execute(%{"action" => "session_explain", "name" => row.name})

    assert result.status == :waiting
    assert result.signal == :rule
    assert result.signal_order == 3
    assert result.rule_id == "bash_permission"
    assert result.title == "Claude"
    assert " Do you want to proceed?" in result.matched_lines
    assert Repo.get!(Foreman.AgentSession, row.id) == row
    assert Repo.aggregate("agent_receipts", :count) == receipts
  end
end
