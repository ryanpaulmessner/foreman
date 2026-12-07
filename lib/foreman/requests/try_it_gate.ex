defmodule Foreman.Requests.TryItGate do
  @moduledoc """
  A push needs a tried UI tree only when its own change touches configured UI paths.

  The branch's own UI change is the set of UI files that differ between the pushed commit and
  its merge-base with the base. A Works review at commit T covers the push when:

    * T's own UI change holds every file of the push's own UI change (the set did not grow);
    * none of those files changed between T and the push;
    * the base did not change any of those files between T's merge-base and the push's.

  So a merge of the base that only brings other UI files keeps the old review; a base change
  to a file the branch also changes needs a new one. With more than one merge-base (a
  criss-cross history) every merge-base is checked, the strict way.

  A base commit missing from the local clone is fetched once from `origin`, read-only and with
  a time limit. Anything git cannot decide is refused.
  """
  import Ecto.Query
  alias Foreman.Requests.{LocalRefs, OpenPr, Request}

  @fetch_limit 10_000

  def validate(%{"no_try_it" => reason}, _, _, _) when is_binary(reason), do: :ok

  def validate(facts, row, %{"try_it" => %{"paths" => [_ | _] = paths}} = repo, snapshot) do
    base =
      List.first(
        OpenPr.stack_bases(snapshot, facts["remote_branch"], {row.repo_key, row.bead_id})
      ) ||
        Foreman.MergePolicy.base(repo, snapshot["default_branch"])

    path = facts["worktree"]
    pushed = facts["expected_sha"]

    with :ok <- LocalRefs.safe_config(path),
         {:ok, base_sha} <- base_sha(path, base, snapshot),
         :ok <- ensure_commit(path, base_sha),
         {:ok, pushed_bases} <- merge_bases(path, base_sha, pushed),
         {:ok, by_base} <- own_changes(path, pushed_bases, pushed, paths) do
      own = union(by_base)

      push = %{path: path, sha: pushed, base_sha: base_sha, bases: pushed_bases, own: own}

      if own == [] or covered?(push, row.repo_key, paths),
        do: :ok,
        else: missing(row.bead_id, own)
    end
  end

  def validate(_, _, _, _), do: :ok

  defp covered?(push, repo_key, paths) do
    reviews =
      Foreman.Repo.all(
        from r in Request,
          where:
            r.repo_key == ^repo_key and r.kind == "review_ui" and r.state == "answered" and
              fragment("?->>'answer'", r.outcome) == "Works",
          select: r.facts
      )

    Enum.any?(reviews, fn review ->
      Foreman.Requests.Decision.text?(review["url"]) and
        match?({:ok, _}, LocalRefs.sha(review["sha"])) and
        tried_covers?(push, review["sha"], paths)
    end)
  end

  defp tried_covers?(push, tried, paths) do
    with {:ok, since_tried} <- changed(push.path, tried, push.sha, paths),
         true <- disjoint?(since_tried, push.own),
         {:ok, tried_bases} <- merge_bases(push.path, push.base_sha, tried),
         {:ok, by_base} <- own_changes(push.path, tried_bases, tried, paths),
         true <- push.own -- intersection(by_base) == [],
         watched = Enum.uniq(push.own ++ union(by_base)),
         true <- disjoint?(since_tried, watched),
         {:ok, base_moved} <- base_moved(push.path, tried_bases, push.bases, paths) do
      disjoint?(base_moved, watched)
    else
      _ -> false
    end
  end

  defp base_moved(path, tried_bases, pushed_bases, paths) do
    pairs = for from <- tried_bases, to <- pushed_bases, do: {from, to}

    Enum.reduce_while(pairs, {:ok, []}, fn {from, to}, {:ok, acc} ->
      case changed(path, from, to, paths) do
        {:ok, files} -> {:cont, {:ok, Enum.uniq(acc ++ files)}}
        error -> {:halt, error}
      end
    end)
  end

  defp own_changes(path, bases, sha, paths) do
    Enum.reduce_while(bases, {:ok, []}, fn base, {:ok, acc} ->
      case changed(path, base, sha, paths) do
        {:ok, files} -> {:cont, {:ok, [files | acc]}}
        error -> {:halt, error}
      end
    end)
  end

  defp union(lists), do: lists |> Enum.concat() |> Enum.uniq()

  defp intersection([]), do: []

  defp intersection([first | rest]),
    do: Enum.reduce(rest, first, fn files, acc -> Enum.filter(acc, &(&1 in files)) end)

  defp disjoint?(left, right), do: not Enum.any?(left, &(&1 in right))

  defp merge_bases(path, left, right) do
    with {:ok, output} <- git(path, ["merge-base", "--all", left, right]) do
      case String.split(output) do
        [] -> {:error, :try_it_diff_failed}
        shas -> {:ok, shas}
      end
    end
  end

  defp base_sha(path, base, snapshot) do
    case get_in(snapshot, ["branches", base]) do
      nil -> LocalRefs.branch(path, base)
      sha -> LocalRefs.sha(sha)
    end
  end

  defp ensure_commit(path, sha) do
    cond do
      commit?(path, sha) -> :ok
      fetch(path, sha) == :ok and commit?(path, sha) -> :ok
      true -> fetch_needed(sha)
    end
  end

  defp commit?(path, sha), do: match?({:ok, _}, git(path, ["cat-file", "-e", sha <> "^{commit}"]))

  # `--refmap=` stops git's opportunistic remote-tracking update, so no ref moves. `timeout`
  # signals its whole process group, so ssh stops with git.
  defp fetch(path, sha) do
    limit = Application.get_env(:foreman, :try_it_fetch_limit, @fetch_limit)

    with timeout when is_binary(timeout) <- System.find_executable("timeout"),
         git when is_binary(git) <- System.find_executable("git") do
      args =
        [
          "--signal=TERM",
          "--kill-after=2",
          :erlang.float_to_binary(limit / 1000, decimals: 3),
          git,
          "-c",
          "gc.auto=0",
          "-c",
          "maintenance.auto=false",
          "-c",
          "protocol.ext.allow=never",
          "-c",
          "credential.helper=",
          "-c",
          "core.sshCommand=ssh -o BatchMode=yes -o ConnectTimeout=5",
          "-c",
          "http.lowSpeedLimit=1",
          "-c",
          "http.lowSpeedTime=10",
          "fetch",
          "--quiet",
          "--no-tags",
          "--no-write-fetch-head",
          "--no-recurse-submodules",
          "--refmap=",
          "origin",
          sha
        ]

      port =
        Port.open({:spawn_executable, timeout}, [
          :binary,
          :exit_status,
          :stderr_to_stdout,
          args: args,
          cd: path,
          env: Enum.map(git_env(), fn {k, v} -> {~c"#{k}", if(v, do: ~c"#{v}", else: false)} end)
        ])

      await(port, limit + 4_000)
    else
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp await(port, wait) do
    receive do
      {^port, {:data, _}} -> await(port, wait)
      {^port, {:exit_status, 0}} -> :ok
      {^port, {:exit_status, _}} -> :error
    after
      wait ->
        Port.close(port)
        :error
    end
  end

  defp changed(path, from, to, paths) do
    with {:ok, output} <-
           git(path, [
             "diff",
             "--no-ext-diff",
             "--no-textconv",
             "--no-renames",
             "--name-only",
             "-z",
             from,
             to,
             "--"
           ]) do
      {:ok,
       output
       |> String.split(<<0>>, trim: true)
       |> Enum.filter(fn file -> Enum.any?(paths, &Foreman.DocLayout.glob?(&1, file)) end)}
    end
  end

  defp git(path, args) do
    case System.cmd("git", ["-c", "advice.graftFileDeprecated=false" | args],
           cd: path,
           env: git_env(),
           stderr_to_stdout: true
         ) do
      {output, 0} -> {:ok, output}
      _ -> {:error, :try_it_diff_failed}
    end
  end

  defp git_env do
    env = for {key, _} <- System.get_env(), String.starts_with?(key, "GIT_"), do: {key, nil}

    env ++
      [
        {"GIT_CONFIG_NOSYSTEM", "1"},
        {"GIT_CONFIG_GLOBAL", "/dev/null"},
        {"GIT_NO_REPLACE_OBJECTS", "1"},
        {"GIT_GRAFT_FILE", "/dev/null"},
        {"GIT_TERMINAL_PROMPT", "0"}
      ]
  end

  defp fetch_needed(sha) do
    {:error,
     %{
       error: "try_it_diff_failed",
       message:
         "The base commit #{String.slice(sha, 0, 12)} is not in this clone and could not be fetched. Run git fetch, then ask again."
     }}
  end

  defp missing(ticket, files) do
    {:error,
     %{
       error: "try_it_missing",
       message:
         "#{ticket} changes #{length(files)} UI files (#{Enum.join(Enum.take(files, 3), ", ")}). Post a review_ui card with --url, --walkthrough and --sha, or pass --no-try-it \"<reason>\"."
     }}
  end
end
