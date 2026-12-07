defmodule Foreman.AgentSessionsPiFileTest do
  @moduledoc """
  fm-132: where the board finds a Pi session file. Pi groups files by cwd under its
  default folder (`<dir>/--<cwd>--/<time>_<id>.jsonl`), and stores them flat
  (`<dir>/<time>_<id>.jsonl`) when `PI_CODING_AGENT_SESSION_DIR` sets the folder.
  """
  use ExUnit.Case, async: true
  alias Foreman.AgentSessions

  @var "PI_CODING_AGENT_SESSION_DIR"

  setup do
    dir = Path.join(System.tmp_dir!(), "pi-file-#{System.unique_integer([:positive])}")
    worktree = Path.join(dir, "work")
    sessions = Path.join(dir, "sessions")
    File.mkdir_p!(worktree)
    File.mkdir_p!(sessions)
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir, worktree: worktree, sessions: sessions}
  end

  defp row(c, id), do: %{harness: "pi", conversation_id: id, workdir: c.worktree}

  defp write(path) do
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "")
    path
  end

  defp project(c),
    do:
      Path.join(
        c.sessions,
        "--" <> (c.worktree |> String.trim_leading("/") |> String.replace("/", "-")) <> "--"
      )

  describe "default layout (folder not from the variable)" do
    test "finds <dir>/--<cwd>--/<time>_<id>.jsonl, and not another id", c do
      path = write(Path.join(project(c), "2026-12-07T10-00-00-000Z_abc.jsonl"))
      opts = [env: %{}, sessions_dir: c.sessions]

      assert AgentSessions.pi_session_file(row(c, "abc"), opts) == path
      assert AgentSessions.resumable?(row(c, "abc"), opts)
      refute AgentSessions.resumable?(row(c, "abd"), opts)
    end

    test "a flat file does not count without the variable", c do
      write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_abc.jsonl"))
      refute AgentSessions.resumable?(row(c, "abc"), env: %{}, sessions_dir: c.sessions)
    end
  end

  describe "flat layout (folder from PI_CODING_AGENT_SESSION_DIR)" do
    test "finds <dir>/<time>_<id>.jsonl, and not another id", c do
      path = write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_abc.jsonl"))
      opts = [env: %{@var => c.sessions}, sessions_dir: c.sessions]

      assert AgentSessions.pi_session_file(row(c, "abc"), opts) == path
      assert AgentSessions.resumable?(row(c, "abc"), opts)
      refute AgentSessions.resumable?(row(c, "abd"), opts)
    end

    test "the grouped layout is still found", c do
      path = write(Path.join(project(c), "2026-12-07T10-00-00-000Z_abc.jsonl"))
      opts = [env: %{@var => c.sessions}, sessions_dir: c.sessions]
      assert AgentSessions.pi_session_file(row(c, "abc"), opts) == path
    end

    test "a relative folder is taken from the session's worktree, as Pi does", c do
      path = write(Path.join([c.worktree, "pi-sessions", "2026-12-07T10-00-00-000Z_abc.jsonl"]))
      opts = [env: %{@var => "pi-sessions"}, sessions_dir: c.sessions]
      assert AgentSessions.pi_session_file(row(c, "abc"), opts) == path
    end

    test "two files with the id: the newest", c do
      write(Path.join(c.sessions, "2026-12-06T09-00-00-000Z_abc.jsonl"))
      newest = write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_abc.jsonl"))
      opts = [env: %{@var => c.sessions}, sessions_dir: c.sessions]
      assert AgentSessions.pi_session_file(row(c, "abc"), opts) == newest
    end
  end

  describe "the id is a whole file-name part" do
    setup c do
      write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_a_bc.jsonl"))
      write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_xabc.jsonl"))
      write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_abc.jsonl.bak"))
      write(Path.join(project(c), "2026-12-07T10-00-00-000Z_xabc.jsonl"))
      %{opts: [env: %{@var => c.sessions}, sessions_dir: c.sessions]}
    end

    test "never a suffix, a substring or a pattern", c do
      for id <- ["bc", "abc", "*", "*abc", "?abc", "a[_]bc", "../sessions/x"] do
        refute AgentSessions.resumable?(row(c, id), c.opts), "matched #{inspect(id)}"
      end

      assert AgentSessions.resumable?(row(c, "a_bc"), c.opts)
      assert AgentSessions.resumable?(row(c, "xabc"), c.opts)
    end

    test "an empty id is never resumable", c do
      write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_.jsonl"))
      refute AgentSessions.resumable?(row(c, ""), c.opts)
    end
  end

  test "an empty variable means the default layout", c do
    write(Path.join(c.sessions, "2026-12-07T10-00-00-000Z_abc.jsonl"))
    refute AgentSessions.resumable?(row(c, "abc"), env: %{@var => ""}, sessions_dir: c.sessions)
  end
end
