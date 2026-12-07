defmodule Foreman.SessionExitLaunchTest do
  use Foreman.DataCase, async: false
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, SessionCaptures, SessionLaunch, SessionTmux}

  setup_all do
    Mix.Task.run("escript.build", ["--no-compile"])
    :ok
  end

  setup do
    socket = "last-screen-scratch"
    dir = Path.join(System.tmp_dir!(), "exit-launch-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    token = Path.join(dir, "token")
    File.write!(token, "last-screen-test-token")

    old =
      Map.new(
        [:token_file, :external_tmux_socket, :planning_tmux_socket],
        &{&1, Application.get_env(:foreman, &1)}
      )

    Application.put_env(:foreman, :token_file, token)
    Application.put_env(:foreman, :external_tmux_socket, socket)
    Application.put_env(:foreman, :planning_tmux_socket, socket)
    server = start_supervised!({Bandit, plug: ForemanWeb.Endpoint, port: 0, ip: {127, 0, 0, 1}})
    {:ok, {_, port}} = ThousandIsland.listener_info(server)

    shell = Path.join(dir, "shell")

    File.write!(
      shell,
      "#!/bin/sh\nif [ \"$1\" = -ilc ]; then exec /bin/sh -c 'read() { tmux wait-for -S prompt-ready; command read \"$@\"; }; '" <>
        "\"$2\"; elif [ \"$1\" = -c ]; then exec /bin/sh -c \"$2\"; else exec /bin/sh; fi\n"
    )

    agent = Path.join(dir, "claude")

    File.write!(
      agent,
      "#!/bin/sh\nprintf 'last agent screen\\n'\ntmux wait-for -S agent-ready\ntmux wait-for agent-exit\nexit 7\n"
    )

    cli = Path.join(dir, "foreman")

    File.write!(
      cli,
      "#!/bin/sh\nFOREMAN_URL=http://127.0.0.1:#{port} FOREMAN_TOKEN_FILE='#{token}' '#{Path.expand("foreman")}' \"$@\"\ntmux wait-for -S capture-done\n"
    )

    for file <- [shell, agent, cli], do: File.chmod!(file, 0o700)

    {_, 0} =
      System.cmd(
        "tmux",
        [
          "-L",
          socket,
          "-f",
          "/dev/null",
          "new-session",
          "-d",
          "-s",
          "scratch",
          "-x",
          "100",
          "-y",
          "20",
          "/bin/sh"
        ],
        env: [{"SHELL", shell}, {"PATH", dir <> ":" <> System.get_env("PATH")}]
      )

    on_exit(fn ->
      System.cmd("tmux", ["-L", socket, "kill-server"], stderr_to_stdout: true)

      for {key, value} <- old do
        if value,
          do: Application.put_env(:foreman, key, value),
          else: Application.delete_env(:foreman, key)
      end

      File.rm_rf!(dir)
    end)

    %{socket: socket, dir: dir, agent: agent}
  end

  test "a default-server launch saves on nonzero exit and ends while press enter remains", c do
    row =
      agent_session(
        name: "exit-build",
        harness: "claude",
        workdir: c.dir,
        conversation_id: Ecto.UUID.generate(),
        pane_id: "%999"
      )

    row = AgentSessions.end_session(row)
    {:ok, row, _} = AgentSessions.fire(row, :resume)
    {:ok, pane} = SessionLaunch.resume(row, executables: %{"claude" => c.agent})
    row |> Ecto.Changeset.change(pane_id: pane) |> Repo.update!()
    exit_agent(c.socket)
    assert %{reason: "exit", output: output} = SessionCaptures.get(row.id)
    assert output =~ "last agent screen"
    assert %{state: "ended", end_reason: "exited"} = AgentSessions.get(row.id)
    {_, 0} = System.cmd("tmux", ["-L", c.socket, "wait-for", "prompt-ready"])
    {screen, 0} = System.cmd("tmux", ["-L", c.socket, "capture-pane", "-p", "-t", pane])
    assert screen =~ "[claude exited] press enter"
  end

  test "a board coordinator launch saves when its agent exits", c do
    id = Ecto.UUID.generate()

    row =
      agent_session(
        id: id,
        name: "exit-coordinator",
        kind: "main_coordinator",
        harness: "claude",
        tmux_server: "board",
        workdir: c.dir
      )

    planning = %{project: "scratch", ticket: row.name, session_id: id, workdir: c.dir}
    {:ok, window} = SessionTmux.launch(planning, "/orient", socket: c.socket, executable: c.agent)

    {pane, 0} =
      System.cmd("tmux", ["-L", c.socket, "display-message", "-p", "-t", window, "\#{pane_id}"])

    row |> Ecto.Changeset.change(pane_id: String.trim(pane)) |> Repo.update!()
    exit_agent(c.socket)
    assert %{reason: "exit", output: output} = SessionCaptures.get(row.id)
    assert output =~ "last agent screen"
  end

  defp exit_agent(socket) do
    {_, 0} = System.cmd("tmux", ["-L", socket, "wait-for", "agent-ready"])
    {_, 0} = System.cmd("tmux", ["-L", socket, "wait-for", "-S", "agent-exit"])
    {_, 0} = System.cmd("tmux", ["-L", socket, "wait-for", "capture-done"])
  end
end
