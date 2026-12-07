# fm-132 and fm-1gs: report

Worktree `/Users/ryanmessner/dev/foreman-worktrees/pi-lookup`, branch `fix/pi-lookup-quiet-pane`, base `2757b36175d7fa807ed2930d59ac95ed90152f7b`. Nothing is committed.

## What changed

- `lib/foreman/agent_sessions.ex:450-505` (fm-132)
  - `resumable?/2` (`resumable?(row, opts \\ [])`). Every caller still calls it with one argument.
  - New public `pi_session_file/2` returns the Pi session file of a row, or nil. It looks in `<sessions dir>/--<cwd>--/` as before. When `PI_CODING_AGENT_SESSION_DIR` is set and not empty, it also looks flat in that folder.
  - A relative folder is expanded from the row's worktree, because that is Pi's cwd in the pane. `~` is expanded too.
  - The seam: `opts[:env]` (a map like `System.get_env/0`'s, default the real environment) and `opts[:sessions_dir]` (default: the `:pi_sessions_dir` setting). The tests never change the real environment or the app setting.
  - Matching: the board lists each folder (`File.ls`) and splits each name at its first `_`. The part after it must be exactly `<id>.jsonl`. Pi's time part (`2026-12-07T10-00-00-000Z`) has no `_`. There is no wildcard and no shell, so `*`, `?`, `[..]`, `../` and suffixes of other ids never match. An empty id never matches.
  - More than one match: the newest wins, by the time in the name.
- `config/runtime.exs:58-59`: the comment now says that Pi keeps files flat in that folder. There is no config change.
- `test/foreman/agent_sessions_pi_file_test.exs` (new, async, no database).
- `test/foreman/session_output_observer_test.exs:87-99,119` (fm-1gs): a `shows/4` helper polls `capture-pane` until the pane shows `started`. It checks every 50 ms, at most 100 times (5 s), then fails. It runs outside the logged runner, before the first tick. This is a test change only.

## How Pi names the files (from Pi's source, v1.8.0)

I did not run a real Pi. Pi's source proves the pattern:

- `dist/core/session-manager.js:733-735`: `fileTimestamp = timestamp.replace(/[:.]/g, "-")` and `join(this.getSessionDir(), `${fileTimestamp}_${this.sessionId}.jsonl`)`.
- `dist/core/session-manager.js:665-670`: `sessionDir` is the custom folder when one is given (flat), else `getDefaultSessionDirPath(cwd)` = `<agent dir>/sessions/--<cwd with / \ : as ->--` (`:293-298`).
- `dist/main.js:606-609`: the custom folder comes from `--session-dir`, then `PI_CODING_AGENT_SESSION_DIR`, then the `sessionDir` setting.
- `dist/main.js:384-391`: `--session-id <id>` (the board's resume command) uses `SessionManager.findById(cwd, id, sessionDir)` (`session-manager.js:1467-1486`). That reads the flat folder, matches the header id, and, for a custom folder, keeps only files whose header cwd is the current cwd.
- A real file in the default folder, read-only: `~/.pi/agent/sessions/--Users-ryanmessner-dev-foreman--/2026-10-30T14-37-12-601Z_01a18d3e-4c18-7548-95d6-9592bf11dc66.jsonl`.

Can one id match more than one flat file? Yes, but only in an edge case. `pi --session-id X` in cwd B, with X already in the flat folder for cwd A, does not find it (the cwd filter) and makes a second `<time>_X.jsonl`. The board makes a new uuid for each session and a row keeps its workdir, so this should not happen in practice. The newest-wins rule covers it.

## Other places that build a Pi session file path

- Resume (`lib/foreman/session_launch.ex:33`) runs `pi --session-id <id>` in the worktree and builds no path. Pi finds the file itself.
- Model fallback (`session_model_resume.ex:32`), restart batches (`restart_batches.ex:91`), controls, session page and planning component all call `AgentSessions.resumable?/1`, so they get the fix.
- The test helpers in `restart_batches_test.exs:23-28` and `session_lifecycle_context_test.exs:339-364` build the default layout. They are still correct and pass. No other `lib/` code builds a `.pi/agent/sessions` path (`grep -rn 'pi_sessions\|SESSION_DIR\|\.jsonl' lib config`).

## Evidence

fm-132 acceptance:

| Acceptance line | Test |
|---|---|
| When the folder comes from `PI_CODING_AGENT_SESSION_DIR`, the lookup also finds `<dir>/*_<id>.jsonl` | `test/foreman/agent_sessions_pi_file_test.exs:54` (found, and `abd` not found), `:63` (grouped layout still found), `:69` (relative folder), `:75` (newest of two) |
| Test for both layouts | Default: `:38` (found, other id not found). Flat: `:54`. The flat layout only with the variable: `:47` (no variable) and `:107` (empty variable) |
| Brief: id matched as a whole part, never as a pattern | `:92` (`bc`, `*`, `*abc`, `?abc`, `a[_]bc`, `../sessions/x` not found; `a_bc`, `xabc` found), `:101` (empty id) |

- Red first: all 9 new tests failed before the change (`resumable?/2 is undefined`). They pass after it.
- Old tests on the default layout still pass: `session_lifecycle_context_test.exs:339`, `restart_batches_test.exs`.

fm-1gs:

- **Reproduced** with a temporary edit, since removed: `sleep 1; echo started` in the pane and a 2.1 s pause after the first tick, to act like a loaded machine. Result: `assert row.state == "idle"`, left `"working"`. That is the ticket's failure.
- With `shows(c, pane, "started")` added and the same edit still in place, the test passed.
- **Repeat runs** of the final test (`session_output_observer_test.exs:108`):
  - 20 runs in a row: 20 × `1 test, 0 failures`.
  - 5 runs while a second full `mix test --max-cases 4` (partition `pi-lookup-load`, PID 65570) ran: 5 × `1 test, 0 failures`. Load average was about 24.

## Gate

- Touched suites: `agent_sessions_pi_file_test`, `session_output_observer_test`, `session_lifecycle_context_test` and `restart_batches_test` gave 47 tests, 0 failures.
- Full suite (`mix test --max-cases 4`, partition `pi-lookup`):
  - Base: 2652 tests, 29 failures.
  - Final: 2661 tests, 27 failures.
  - `comm -13 base final` is empty: no new failures. The two base-only failures (CLIConfirmationTest deadline, CLITransportTest escript) are known flakes.
  - All 27 final failures are in `/private/tmp/main-health/a.txt`.
  - The load run (second partition) also has nothing new against the base.
  - Lists: `/private/tmp/pi-lookup/{base,final,load}-fail.txt`.
- `mix precommit` stops at `foreman.hygiene` (`operator_path: 1`). The only tracked or new file with an operator path is `tickets/fm-4sj.md` (known). I ran the remaining steps one by one:
  - `compile --warnings-as-errors --force`: clean.
  - `format --check-formatted`: clean.
  - Python `unittest`: 24 tests OK.
  - `test`: the full suite above.

## Review (own diff against 2757b36, axes in order)

### Standards
- Critical: none.
- Important: none.
- No state-machine finding: this is a plain file lookup with no state.
- Minor: `pi_session_file/2` is public mostly so tests can check which file wins. It documents the newest-wins contract, so I kept it.
- Minor: each Pi `resumable?` call reads `System.get_env/0` and lists the flat folder. A flat folder with very many files, on a page with many Pi rows, costs one directory list per row. The live board does not set the variable. I left it.
- The comments added (`<time>_<id>.jsonl` split, the test helper) explain Pi and tmux behaviour, which we cannot change. They are allowed.

### Spec (fm-132, fm-1gs)
- Critical: none.
- Important: none.
- All fm-132 acceptance lines and the brief's rules are covered: flat only with the variable, whole-part match, newest wins, the seam passes the environment in, every caller is consistent.
- fm-1gs is done as the ticket says, as a test-only change.
- Small additions inside scope: the whole-part match also replaces the wildcard in the default layout, so both layouts use one rule. A relative or `~` folder is expanded the way Pi expands it.
- Minor, left open: for a flat file Pi also checks that the header `cwd` equals the cwd (`findById`). The board checks only the file name, as the brief says. If the same id existed for another worktree only, the board would offer Resume and Pi would start a new session with that id. This should not happen in practice (see above).

No Critical or Important findings, so nothing to re-gate.

## Open / possible new work (not filed)

1. The board's `pi_project/1` turns only `/` into `-`. Pi also turns `\` and `:` into `-` (`session-manager.js:296`). A worktree path with `:` would not be found in the default layout. This was there before; it is a one-line fix.
2. The board finds the folder from its own environment. The resumed pane gets its environment from the tmux server and the login shell (`session_launch.ex:154-190` clears the board's environment). If the two differ, the board and Pi look in different folders. This only matters for previews.
3. Pi's `sessionDir` setting in `settings.json` also gives the flat layout. The board does not read it. The brief limits the fix to the variable.
4. Left behind: the scratch test database for partition `pi-lookup-load` (and `pi-lookup`), and logs in `/private/tmp/pi-lookup/`. The load run (PID 65570) has ended. I started no tmux server of my own. The test servers come from `Foreman.TestTmux` and are removed on exit.
