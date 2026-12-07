# fm-txy report: the test suite ended live build rows

Worktree `/Users/ryanmessner/dev/foreman-worktrees/live-leak`, branch `fix/test-live-leak`, base `818ad5ac8d0830e746f7db5b0e259dabcb986063`. Nothing is committed.

## Cause

`Foreman.SessionTmuxTest` test "service variables introduced by login startup are removed before Claude" (`test/foreman/session_tmux_test.exs:247`) runs the coordinator launch line from `SessionTmux.coordinator_wrapper/3` directly with `System.cmd("/bin/sh", ["-c", command], env: [{"SHELL", shell}])` (`:268`). It does not run it in a scratch tmux pane. The child process gets the whole environment of the `mix test` BEAM, which is the build pane's environment:

- `TMUX=/private/tmp/tmux-504/default,…` and `TMUX_PANE=%<build pane>`
- `FOREMAN_URL` (or no value, which means the default `http://127.0.0.1:4747`, the live board)
- `FOREMAN_TOKEN_FILE` (exported by `~/.zshrc.local`)

The fake agent exits at once. The line then runs `; foreman session capture;` (`lib/foreman/session_tmux.ex:697`) with `foreman` from PATH, which is `~/.local/bin/foreman`. The capture reads `$TMUX_PANE`, which is the build's own pane on the default server, and posts `session_capture` with `session=x-1.2` (the test's ticket; the line sets `FOREMAN_SESSION` to it), `tmux_pane=%<build pane>` and `tmux_socket=/private/tmp/tmux-504/default`. On the live board, `resolve_asker/1` finds no row named `x-1.2`. `live_by_pane` then finds the build's own live row on the default server. Since 818ad5a, `record_exit/1` saves that screen as the exit capture and ends the row with `exited`. The test is async and runs early, about 10 s into the test run. With compile time added, that matches the 70 to 100 s after launch in the ticket.

Previews are not a cause. A preview has `PREVIEW=1`, and launch and resume refuse with that set (`lib/foreman/session_tmux.ex:5`, `:65`, `:131`; `lib/foreman/session_resume.ex:42`). `bin/devserve.py` also removes `FOREMAN_URL`, `FOREMAN_TOKEN`, `FOREMAN_DATABASE_URL` and `TMUX` from the preview environment (`test/scripts/test_devserve.py:65`).

### Evidence

- **Trap.** A local HTTP listener on 127.0.0.1:4919 logged every request. I ran the full base suite with `FOREMAN_URL` pointed at the trap and my real `TMUX`/`TMUX_PANE` (%1441) in place. Only `session_capture` calls arrived (log `/private/tmp/live-leak/trap-base.log`, copied here):
  ```
  17:37:21 POST /api/commands session_capture session=x-1.2       pane=%1441 socket=/private/tmp/tmux-504/default
  17:40:41 POST /api/commands session_capture session=coordinator pane=%0    socket=/private/tmp/tmux-504/fm-coordinator-test-320d7a67…
  17:40:42 (same, ×3 more)
  17:40:44 POST /api/commands session_capture session=coordinator pane=%0    socket=…/fm-coordinator-test-ee8e91fd…
  17:40:45 POST /api/commands session_capture session=coordinator pane=%2    socket=…/fm-coordinator-test-ee8e91fd…
  ```
- **The test alone.** `mix test test/foreman/session_tmux_test.exs:247` produced the single `x-1.2 / %1441 / default` call.
- **Live data (read-only SELECT on `foreman_dev`).** `ui-polish` (%1439) and `ask-proof` (%1438) are default-server rows, `ended/exited`, with `reason=exit` captures.

### Every live-board call the suite made

1. `session_capture` from SessionTmuxTest:247, for the build's own pane on the default server. This is what ends the row.
2. Six `session_capture` calls from `Foreman.CoordinatorIntegrationTest`. They come from real scratch panes on `fm-coordinator-test-*` sockets, with `session=coordinator`, and the scratch servers inherit `FOREMAN_URL`. On the live board, `server_for_socket` gives `nil` for those sockets, so `resolve_asker` accepts a live row named `coordinator` by name alone. If such a row exists, its capture is overwritten, and it is ended if it is on the default server.
3. None of the following came out of the suite: asks, session state, hooks, events, other paths. The suite also printed `The board does not know this session (name live-leak, pane %1441)` twice. That is in-process CLI tests reading the build's `FOREMAN_SESSION`/`TMUX_PANE` against their own test endpoint, not a live call. After the fix it is gone (0 in the final logs).

Two more paths found while reading the code. The suite did not take them in the base run, but they are closed now:

- **Spool fallback.** When the board cannot be reached, the CLI writes non-transient commands to Postgres `spooled_events`. It uses `PGDATABASE`, which defaults to `foreman_dev`, the live board's database, and the live board replays them (`lib/foreman/cli_transport.ex:323-337`). Pointing tests at a dead URL alone would have sent leaked asks and events into that queue.
- **Login shell.** A `$SHELL -ilc` line that runs the real zsh reloads `~/.zshrc.local`, which exports `FOREMAN_URL=http://127.0.0.1:4747` and the live `FOREMAN_TOKEN_FILE`. That restores the live board whatever the test environment says. I proved this by mistake (see Open item 1).

## What changed

1. **`test/support/test_env.ex`** (new) and **`test/test_helper.exs:3`**. `Foreman.TestEnv.apply!/0` runs before anything else in the suite. It does four things:
   - sets `FOREMAN_URL=http://127.0.0.1:9` (dead)
   - sets `PGDATABASE=foreman_test_no_spool`, a database that does not exist, so a spool fails and nothing is queued
   - sets `SHELL=/bin/sh`, so `$SHELL -ilc` launch lines cannot reload the zsh profile
   - clears `FOREMAN_TOKEN_FILE FOREMAN_TOKEN FOREMAN_SESSION FOREMAN_PARENT FOREMAN_ACTOR FOREMAN_TICKETS FOREMAN_COORDINATOR_WORKDIR FOREMAN_DATABASE_URL DATABASE_URL TMUX TMUX_PANE ENV BASH_ENV`

   Every process and tmux server a test starts inherits this OS environment, so no per-test change is needed. Tests that need a board, token or spool already pass their own.
2. **`lib/foreman/session_captures.ex:125,138`**. `record_exit/1` now saves and ends only when the request's `tmux_pane` equals the row's `pane_id` and the request's tmux server, resolved from `tmux_socket`, is known and names the row's server (`same_servers`). Otherwise it returns `{:error, :not_own_pane}` (HTTP 422) and saves nothing. This closes call type 2 above. It would not have stopped call 1, because that request really did come from the row's own pane and server; the test-side guard is what stops call 1. The launch lines are not changed.

## Tests (acceptance lines)

| Acceptance | Proof |
| --- | --- |
| Exact path named with evidence | The Cause section; trap log; `test/foreman/session_tmux_test.exs:247,268`; `lib/foreman/session_tmux.ex:697` |
| Suite and previews cannot reach the live board; a test proves it | `test/foreman/suite_environment_test.exs:14` (environment is safe) and `:24`. The second test runs the built escript through the `exec "$SHELL" -ilc` form: `session capture` says it needs a pane; `progress` with no token gives `token_missing … command was not queued`; with a token it gives `not_saved` (dead URL, dead spool). Red check: with `apply!` commented out, both tests fail. Previews: see Cause |
| `record_exit` does not end a row unless the request comes from its own pane and server | `test/foreman/session_captures_test.exs:282` (unknown tmux server with the same pane number, no pane, a row with no pane: all 422 `:not_own_pane`, no capture, row not ended). Red before the change. Real board-launched exits still save and end: `test/foreman/session_exit_launch_test.exs` (both tests green), `session_captures_test.exs:198` (it now sets the scratch socket as the external server, as the real board config does) |
| A full `mix test` inside a registered Pi build leaves its row untouched (scratch board) | Scratch-board proof below |

Trap after the fix: a full suite with `FOREMAN_URL` set to the trap logged **0 calls** (`/private/tmp/live-leak/final-suite.log`). An earlier run had `TestEnv`'s dead URL pointed at the trap on purpose. Its only call was the new guard test's own deliberate `progress` probe. Nothing else came from the suite.

## Scratch-board proof

The scratch board ran on 127.0.0.1:4852 with `FOREMAN_ROLE=all` and `PREVIEW=1`. It used database `foreman_live_leak_preview`, config dir `/private/tmp/live-leak/board/config` (notifications off) and its own token file. Both sockets were set to `live-leak-scratch`, and the pane was `%0` on `tmux -L live-leak-scratch`, running `/bin/sh` with `FOREMAN_URL=http://127.0.0.1:4852`, the scratch token and `FOREMAN_SESSION` set.

- **Before the fix** (`git stash -u`, base code): I registered `scratch-build` from the pane and ran `mix test test/foreman/session_tmux_test.exs:247` there. Result: row `scratch-build | %0 | default | ended | exited`, with an `exit` capture at 22:50:42Z.
- **After the fix**: I registered `scratch-after`, then later `scratch-final`, and ran the full `mix test --max-cases 4` in the pane: 2676 tests, 27 failures (the base list). Both rows stayed `starting`, with no end reason and no capture. The server log shows 0 `/api/` requests during the suite. `spooled_events` = 0. The board answered HTTP 200 before and after the final run. The first board process got a SIGTERM I did not send at 17:58, about 4 min after the `scratch-after` run ended. That is why I repeated the run as `scratch-final` with a new board.

## Review (diff vs 818ad5a)

### Standards

- Fixed (Minor): the new record_exit test matched any 422. It now asserts `:not_own_pane`.
- No other findings. Formatting is clean, there are no warnings, and the new test helper module is in `test/support` (compiled for test only). The environment mutation happens once, before `ExUnit.start`.

### Spec (fm-txy)

All four acceptance lines are covered (table above). The two extra guards (`PGDATABASE`, `SHELL`) are not extra scope. Without them, a dead `FOREMAN_URL` either moves the leak into the spool or gets undone by the shell profile.

### Risk

`record_exit` serves real exits.

- **Live config.** `board.sh` runs one tmux server, and both sockets are `default`. A board-launched session's `$TMUX` socket basename `default` maps to `default`, and `same_servers("default")` gives `["board","default"]`. So default and board rows on their own pane still pass. `session_exit_launch_test.exs` covers the end-to-end launch line (default row ends; board coordinator saves) with both sockets on one scratch server.
- **Pane id not saved yet.** If the agent exits before the new `pane_id` is stored, the capture is refused. Before this change, a stale non-nil `pane_id` was refused too. Only a row with `pane_id` nil behaves differently, and such a row cannot be told apart from a stranger.
- **Suite.** The full-suite failure list equals the base list and main's list (`comm` empty both ways).

No Critical or Important findings remain.

## Open / new work for the coordinator

1. **I ended my own live row.** During the red check for the guard test, I ran it with `TestEnv.apply!` commented out. The test ran `exec "$SHELL" -ilc 'foreman session capture'` with the real zsh. `.zshrc.local` restored `FOREMAN_URL=4747` and the token, so it ended my live row `live-leak` (ended/exited, exit capture at 22:49:33Z). This was the same bug through a second path; the `SHELL=/bin/sh` guard closes it. Per the brief, I did not repair the row.
2. **New ticket suggestion:** the server still trusts any `foreman session capture` run from the row's own pane, for example by hand, or by any tool with the pane's environment. A stronger check would end the row only when the pane's foreground process is no longer the agent (pane `current_command` is the shell or `foreman`). This is not built here.
3. **Opt-in host mode.** `FOREMAN_HOST_ACCEPTANCE=1` in `test/foreman/pane_environment_test.exs:152` deliberately uses the real `$SHELL`, `HOME` and `~/.local/bin/foreman`, so its panes load the live URL and token. It is off by default; worth a note or a guard.

## Final gate

- `mix precommit` stops at `foreman.hygiene` (`%{operator_path: 1}`, the known `tickets/fm-4sj.md`). I ran the remaining steps separately:
  - `compile --warnings-as-errors`: clean
  - `format --check-formatted`: clean
  - `python3 -B -m unittest discover -s test/scripts`: 24 tests OK
  - `mix test --max-cases 4`: 6 properties, 2676 tests, 27 failures; `comm` against the base run and against `/private/tmp/main-health/a.txt` is empty both ways
- Touched suites, run together: `session_captures_test`, `suite_environment_test`, `session_exit_launch_test`, `coordinator_integration_test`, `pane_environment_test`, `cli_transport_test`: 48 tests, 0 failures.

## Processes started and stopped (all by PID)

| PID | What | Stopped |
| --- | --- | --- |
| 4024 | trap listener, port 4919 | `kill 4024` |
| 59528 | trap on port 9 | exited on its own (bind refused) |
| 87058 | scratch board #1 (`mix phx.server`) | got SIGTERM at 17:58 (not from me); gone |
| 46374 | scratch board #2 (beam in scratch tmux window) | `kill 46374` |
| 88106 | tmux server `-L live-leak-scratch` | `tmux -L live-leak-scratch kill-server`; socket file removed |

Database `foreman_live_leak_preview` dropped. No command touched the default, `foreman` or `board` tmux servers. Scratch files are in `/private/tmp/live-leak/`.
