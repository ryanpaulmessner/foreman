defmodule Foreman.TryItGateTest do
  @moduledoc "The try-it gate against real git history: a remote, a clone, branches and merges."
  use Foreman.DataCase, async: false
  alias Foreman.Requests.TryItGate

  @page "lib/foreman_web/page.ex"
  @other_page "lib/foreman_web/other.ex"
  @five_lines "one\ntwo\nthree\nfour\nfive\n"

  setup do
    root = Path.join(System.tmp_dir!(), "try-it-gate-#{System.unique_integer([:positive])}")
    remote = Path.join(root, "remote")
    work = Path.join(root, "work")
    File.mkdir_p!(remote)
    on_exit(fn -> File.rm_rf!(root) end)

    git(remote, ["init", "-b", "main"])
    identity(remote)
    commit(remote, %{@page => @five_lines, @other_page => "other one\n", "README" => "readme\n"})
    {_, 0} = System.cmd("git", ["clone", "-q", remote, work], stderr_to_stdout: true)
    identity(work)
    git(work, ["checkout", "-b", "feature"])

    %{remote: remote, work: work}
  end

  defp git(dir, args) do
    {out, 0} = System.cmd("git", args, cd: dir, stderr_to_stdout: true)
    String.trim(out)
  end

  defp identity(dir) do
    git(dir, ["config", "user.name", "Fixture"])
    git(dir, ["config", "user.email", "fixture@example.com"])
  end

  defp commit(dir, files, message \\ "change") do
    for {file, content} <- files do
      File.mkdir_p!(Path.dirname(Path.join(dir, file)))
      File.write!(Path.join(dir, file), content)
    end

    git(dir, ["add", "-A"])
    git(dir, ["commit", "-q", "-m", message])
    git(dir, ["rev-parse", "HEAD"])
  end

  defp edit_line(dir, file, from, to) do
    content = File.read!(Path.join(dir, file))
    String.replace(content, from, to, global: false)
  end

  # Base (main) moves on the remote; the clone fetches it and merges it into feature.
  defp merge_base_in(work) do
    git(work, ["fetch", "-q", "origin"])
    git(work, ["merge", "-q", "--no-edit", "origin/main"])
    git(work, ["rev-parse", "HEAD"])
  end

  defp tried(sha) do
    Foreman.Repo.insert!(%Foreman.Requests.Request{
      actor: "pi",
      repo_key: "sample",
      bead_id: "s-1",
      kind: "review_ui",
      state: "answered",
      facts: %{"url" => "http://localhost:4000", "sha" => sha},
      outcome: %{"answer" => "Works"}
    })
  end

  defp validate(work, pushed, base_sha) do
    facts = %{
      "worktree" => work,
      "local_branch" => "feature",
      "remote_branch" => "feature",
      "expected_sha" => pushed
    }

    row = %{repo_key: "sample", bead_id: "s-1"}
    repo = %{"key" => "sample", "try_it" => %{"paths" => ["lib/foreman_web/**"]}}

    snapshot = %{
      "default_branch" => "main",
      "branches" => %{"main" => base_sha},
      "change_requests" => []
    }

    TryItGate.validate(facts, row, repo, snapshot)
  end

  defp refs(dir), do: git(dir, ["for-each-ref", "--format=%(refname) %(objectname)"])

  describe "fm-ekd: only the branch's own page change counts" do
    test "tried commit + a merge of the base that changed other page files passes", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{@other_page => "other two\n"})
      pushed = merge_base_in(work)

      assert validate(work, pushed, base) == :ok
    end

    test "the base merged in two times still passes", %{remote: remote, work: work} do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      commit(remote, %{@other_page => "other two\n"})
      merge_base_in(work)
      commit(work, %{"backend.ex" => "backend\n"})
      base = commit(remote, %{@other_page => "other three\n", "lib/foreman_web/new.ex" => "new"})
      pushed = merge_base_in(work)

      assert validate(work, pushed, base) == :ok
    end

    test "a criss-cross history (two merge bases with the tried commit) still passes", %{
      remote: remote,
      work: work
    } do
      early = commit(work, %{"backend.ex" => "backend\n"})
      git(work, ["push", "-q", "origin", "#{early}:refs/heads/early"])
      commit(remote, %{"main.txt" => "main\n"})
      merge_base_in(work)
      git(remote, ["merge", "-q", "--no-edit", "--no-ff", "early"])
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{@other_page => "other two\n"})

      pushed = merge_base_in(work)
      assert [_, _] = String.split(git(work, ["merge-base", "--all", tried_sha, base]))
      assert validate(work, pushed, base) == :ok
    end

    test "a merge where the base changed a page file the branch also changes is refused", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{@page => edit_line(remote, @page, "five", "FIVE")})
      pushed = merge_base_in(work)

      assert {:error, %{error: "try_it_missing", message: message}} =
               validate(work, pushed, base)

      assert message =~ @page
    end

    test "a merge that keeps the branch's side of a page file the base changed is refused", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{@page => edit_line(remote, @page, "one", "uno")})
      git(work, ["fetch", "-q", "origin"])
      git(work, ["merge", "-q", "--no-edit", "-X", "ours", "origin/main"])
      pushed = git(work, ["rev-parse", "HEAD"])
      assert File.read!(Path.join(work, @page)) =~ "ONE"

      assert {:error, %{error: "try_it_missing"}} = validate(work, pushed, base)
    end

    test "a new page change of the branch's own after the tried commit is refused", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{@other_page => "other two\n"})
      merge_base_in(work)
      pushed = commit(work, %{@page => edit_line(work, @page, "three", "THREE")})

      assert {:error, %{error: "try_it_missing"}} = validate(work, pushed, base)
    end

    test "a new page file of the branch's own after the tried commit is refused", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      tried(tried_sha)
      base = commit(remote, %{"backend.ex" => "backend\n"})
      merge_base_in(work)
      pushed = commit(work, %{"lib/foreman_web/added.ex" => "added\n"})

      assert {:error, %{error: "try_it_missing", message: message}} =
               validate(work, pushed, base)

      assert message =~ "added.ex"
    end

    test "a branch with no page change needs no try-it", %{remote: remote, work: work} do
      pushed = commit(work, %{"backend.ex" => "backend\n"})
      base = git(remote, ["rev-parse", "HEAD"])

      assert validate(work, pushed, base) == :ok
    end

    test "a branch with a page change and no tried commit is refused", %{
      remote: remote,
      work: work
    } do
      pushed = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      base = git(remote, ["rev-parse", "HEAD"])

      assert {:error, %{error: "try_it_missing"}} = validate(work, pushed, base)
    end
  end

  describe "fm-6z5: a base commit the clone has not fetched" do
    test "is fetched read-only, then compared", %{remote: remote, work: work} do
      pushed = commit(work, %{"backend.ex" => "backend\n"})
      base = commit(remote, %{@other_page => "other two\n"})
      before = refs(work)
      status = git(work, ["status", "--porcelain"])

      assert {_, status_code} =
               System.cmd("git", ["cat-file", "-e", base <> "^{commit}"],
                 cd: work,
                 stderr_to_stdout: true
               )

      refute status_code == 0

      assert validate(work, pushed, base) == :ok
      assert git(work, ["cat-file", "-t", base]) == "commit"
      assert refs(work) == before
      assert git(work, ["status", "--porcelain"]) == status
      refute File.exists?(Path.join(work, ".git/FETCH_HEAD"))
    end

    test "is fetched, and the branch's page change is still compared", %{
      remote: remote,
      work: work
    } do
      tried_sha = commit(work, %{@page => edit_line(work, @page, "one", "ONE")})
      pushed = commit(work, %{@page => edit_line(work, @page, "two", "TWO")})
      tried(tried_sha)
      base = commit(remote, %{@other_page => "other two\n"})

      assert {:error, %{error: "try_it_missing"}} = validate(work, pushed, base)
    end

    test "that cannot be fetched is refused with the fetch hint", %{work: work} do
      pushed = commit(work, %{"backend.ex" => "backend\n"})

      assert {:error, %{error: "try_it_diff_failed", message: message}} =
               validate(work, pushed, String.duplicate("a", 40))

      assert message =~ "git fetch"
      assert message =~ "ask again"
    end

    test "a fetch that hangs stops at the time limit and is refused", %{work: work} do
      {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true])
      {:ok, port} = :inet.port(listener)
      on_exit(fn -> :gen_tcp.close(listener) end)
      git(work, ["remote", "set-url", "origin", "ssh://git@127.0.0.1:#{port}/repo.git"])
      Application.put_env(:foreman, :try_it_fetch_limit, 1_000)
      on_exit(fn -> Application.delete_env(:foreman, :try_it_fetch_limit) end)
      pushed = commit(work, %{"backend.ex" => "backend\n"})

      {micros, result} =
        :timer.tc(fn -> validate(work, pushed, String.duplicate("b", 40)) end)

      assert {:error, %{error: "try_it_diff_failed", message: message}} = result
      assert message =~ "git fetch"
      assert micros >= 900_000 and micros < 6_000_000
    end
  end
end
