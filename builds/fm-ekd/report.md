# fm-ekd + fm-6z5: try-it gate report

Branch `fix/try-it-gate` (worktree `foreman-worktrees/try-it-gate`). Nothing is committed: the changes are in the working tree only.

## What changed

`lib/foreman/requests/try_it_gate.ex`
- **fm-ekd.** The gate now looks only at the branch's own UI change. That change is the set of UI files that differ between the pushed commit P and its merge-base with the base. A Works review at commit T covers the push only when all three of these hold:
  1. No file in the push's own set changed between T and P. Files the branch changed at T must not change either.
  2. T's own set contains every file in the push's own set, so the set did not grow.
  3. The base did not change any of those files between T's merge-base and P's merge-base.

  Every git read uses `merge-base --all`. For a criss-cross history the gate uses the strict choice at each step: the union for the push's set, and the intersection for the subset check against T. If a git read fails, that review does not cover the push.
- The old rule ("all UI files at T equal those at P") is gone. Under the new rules, a merge that keeps the branch's side of a file the base also changed (`-X ours`) is refused. The old rule passed it. The ticket asks for this: "A base change that touches the same page file as the branch still needs a new try-it."
- **fm-6z5.** If the base commit is not in the clone, the gate runs one `git fetch origin <sha>`. The fetch uses `--no-tags --no-write-fetch-head --no-recurse-submodules --refmap=` with `gc.auto=0`, `maintenance.auto=false`, `protocol.ext.allow=never`, an empty credential helper, ssh in `BatchMode` with `ConnectTimeout=5`, and the HTTP low-speed limits. It runs under `timeout --signal=TERM --kill-after=2 10s` (`:try_it_fetch_limit`, default 10 000 ms). The gate also has its own receive limit as a second guard. If the commit is still missing after the fetch, the gate refuses with `try_it_diff_failed` and the message: "The base commit <sha12> is not in this clone and could not be fetched. Run git fetch, then ask again."
- The refusal codes did not change. Other git failures still return the bare `:try_it_diff_failed`.

`test/foreman/push_try_it_test.exs:131`: in the existing "unavailable git objects" test, the refusal now carries the message, so the test checks for it.

`test/foreman/try_it_gate_test.exs` (new): 13 tests against real git repos (a remote, a clone, branches and merges).

## Acceptance → tests

| Acceptance line | Test |
|---|---|
| fm-ekd: tried + base merge, base changed other UI files → pass | `test/foreman/try_it_gate_test.exs:95` (also `:107` base merged twice, `:119` true criss-cross with two merge bases, asserted) |
| fm-ekd: base changed a UI file the branch also changes → `try_it_missing` | `:137` (clean merge), `:152` (merge keeps the branch side) |
| fm-ekd: new own UI change after the tried commit → refused | `:167` (edit), `:180` (new file) |
| fm-6z5: gate fetches a base commit it does not have | `:215` (checks the commit was missing first and is present afterwards; refs, `git status` and FETCH_HEAD unchanged), `:236` (compares after the fetch) |
| fm-6z5: otherwise the refusal says run git fetch, then ask again | `:248`, `test/foreman/push_try_it_test.exs:131` |
| Brief: a fetch must not hang | `:258` (an ssh remote that never answers; returns between 0.9 s and 6 s with the hint) |
| Brief: no UI change → no try-it | `:196` (and `:203`: a UI change with no review is still refused) |

## Evidence

- Red first: before the change, 8 of the 13 new tests failed against the old gate.
- `mix test test/foreman/try_it_gate_test.exs test/foreman/push_try_it_test.exs test/foreman/cli_results_test.exs test/foreman/cli_confirmation_test.exs`: 88 tests, 0 failures. Re-run after the review fixes: the gate and push suites, 33 tests, 0 failures.
- After the tests, no `ssh` or `git fetch` process was left running (`ps`).
- Full suite (`mix test --max-cases 4`, partition `try-it-gate`): 2549 tests, 27 failures. The base had 2536 tests and 27 failures. `comm` between the two failure lists is empty in both directions, and the base list is the same as `/private/tmp/main-health/a.txt`.
- `mix precommit` stops at `foreman.hygiene` (`operator_path: 1`) on the base as well. The cause is `tickets/fm-4sj.md`, which holds a `/Users/...` path at 196532c. It is not from this diff. I ran the remaining precommit steps one by one: `compile --warnings-as-errors` clean, `format --check-formatted` clean, python `test/scripts` OK, and the test results above.

## Review (against 196532c)

**Standards**
- Important: none.
- Minor, fixed: removed a comment that only described the next line ("Every failed git read…"). Rewrote the fetch comment so it only explains git behaviour that is not obvious (`--refmap=` stops the remote-tracking update; `timeout` signals the whole process group). Renamed `present` to `ensure_commit`.
- This code needs no FSM: it is a computation and a git adapter, with no state.

**Spec**
- All acceptance lines of both tickets are met and tested.
- Change of behaviour (on purpose, per the ticket): a review of commit T no longer covers a push just because all UI files are the same as at T. The base must also not have touched the branch's own UI files. Effect: a merge with `-X ours` is now refused.
- Nothing outside the tickets was added. The fetch limit setting exists only so the hang test can run.

**Risk**
- Safety fact: every result the gate cannot decide becomes a refusal. Git errors inside `tried_covers?` give `false`, which leads to `try_it_missing`. Errors in `validate` give an error. A failed fetch gives the hint refusal. Proof level 4 (`:248`, `:258`, `push_try_it_test.exs:131`).
- Important, fixed: cost. Every answered Works review in the repo is checked, and the new rules need about four git calls per review instead of one. I moved the cheapest check (the T→P diff against the push's own files) first. Unrelated old reviews now stop after one diff, as before.
- Important, fixed: time held. The gate runs inside `Requests.create`, which holds the repo's advisory lock. I lowered the fetch limit from 15 s to 10 s and the ssh connect limit to 5 s. The CLI's first reply limit is 2 s, but it confirms with the same request id for up to 40 s. A retry after a successful fetch finds the commit already local.
- Minor, left open: the fetch always uses the remote named `origin`. On Ryan's checkouts, `origin` is the configured `github` remote (checked for foreman, skills and dotfiles). If `origin` pointed somewhere else, the fetch would fail and the gate would refuse with the hint, which is the safe result.
- Minor, left open: an HTTPS `origin` that needs credentials cannot be fetched, because the gate clears git's global config and credential helper. The gate then refuses with the hint. All of Ryan's `origin` remotes use ssh.
- Minor, left open: the fetch needs `timeout` (coreutils) on PATH. Without it the gate refuses with the hint.
- Cleared: no refs or files change. `:215` asserts that `for-each-ref`, `git status --porcelain` and the missing FETCH_HEAD are all unchanged after the fetch.

## Other open items

- None from this work. There is a separate problem from before this change, not ticketed by me: `tickets/fm-4sj.md` holds an operator path, so `mix precommit` fails at `foreman.hygiene` on main. The coordinator may want a ticket for it.

## Final gate output

```
mix test (full): 5 properties, 2549 tests, 27 failures   # same 27 as base 196532c (comm empty both ways)
touched suites: 88 tests, 0 failures
compile --warnings-as-errors: ok; format --check-formatted: ok; python test/scripts: OK
foreman.hygiene: fails on base too (tickets/fm-4sj.md operator_path)
```
