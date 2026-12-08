defmodule Foreman.SuiteEnvironmentTest do
  @moduledoc """
  fm-txy: the suite and every process it starts cannot reach a real board. A build runs
  the suite inside its own pane, with its pane, session, token file and board URL in the
  environment; `test_helper.exs` replaces them before any test runs.
  """
  use ExUnit.Case, async: false

  setup_all do
    Mix.Task.run("escript.build", ["--no-compile"])
    :ok
  end

  test "the suite names no real board, token, pane, session or spool database" do
    assert System.get_env("FOREMAN_URL") == Foreman.TestEnv.dead_url()
    assert System.get_env("SHELL") == "/bin/sh"
    assert System.get_env("PGDATABASE") == Foreman.TestEnv.dead_database()

    for name <- Foreman.TestEnv.cleared() do
      assert System.get_env(name) == nil, "#{name} is still set"
    end
  end

  test "a board command from a process the suite starts fails closed" do
    foreman = Path.expand("foreman")
    dir = Path.join(System.tmp_dir!(), "suite-env-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)

    # Through the login-shell form the launch lines use: the profile cannot bring back a board.
    shell = fn line ->
      System.cmd("/bin/sh", ["-c", ~s(exec "$SHELL" -ilc ) <> sh_quote(line)],
        cd: dir,
        stderr_to_stdout: true
      )
    end

    # The exit save has no pane to read.
    {out, _} = shell.(sh_quote(foreman) <> " session capture")
    assert out =~ "session capture needs --pane"

    # No token: nothing is sent, and the spool database does not exist.
    {out, _} = shell.(sh_quote(foreman) <> " progress fm-x1 probe --json")
    assert %{"kind" => "token_missing", "message" => message} = Jason.decode!(out)
    assert message =~ "command was not queued"

    # Even with a token, the board address is dead and nothing is queued.
    token = Path.join(dir, "token")
    File.write!(token, "suite-environment-token")

    {out, _} =
      shell.(
        "FOREMAN_TOKEN_FILE=#{sh_quote(token)} " <>
          sh_quote(foreman) <> " progress fm-x1 probe --json"
      )

    assert %{"kind" => "not_saved"} = Jason.decode!(out)
  end

  defp sh_quote(text), do: "'" <> String.replace(text, "'", "'\\''") <> "'"
end
