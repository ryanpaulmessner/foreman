# fm-eww.7, fm-eww.6, fm-eww.8: fixes after the real restart check

Worktree `foreman-worktrees/recovery-fixes`, branch `fix/recovery-followups`, base `f7c2a80`. Nothing is committed or pushed, and no ticket was changed. Evidence is in `builds/fm-eww.7/evidence/`.

**Result:** all three fixes are in, with tests that fail on the base and pass now. In a real run on the scratch tmux server with stub agents, a Resume put the Pi build of a board-started coordinator back in that coordinator's window (on the base, it got a window of its own). The banner row now reads "claude", not "claude · model unknown". The full suite has the same 27 failures as the base and as main's list.

## What changed

- **fm-eww.7: where a resumed Pi build opens** (`lib/foreman/session_launch.ex:144-179`)
  - Before, `parent_pane/2` needed the parent row's `pane_id`. A coordinator that the board starts has no pane id, so its builds never opened next to it.
  - Now, when the parent is a live board coordinator with no pane id, the board finds its window on the tmux listing by the window's `@foreman-session` tag. Panes tagged `@build` are skipped.
  - When the planning session has a current window, only that window counts: an older window of the same conversation can carry the same tag. `AgentSessions.board_window/1` (`lib/foreman/agent_sessions.ex:1166-1168`) returns that window. `target/1` now uses the same function.
  - Scope: this applies only to a Pi build on the default server. Every other placement stays as it was.
    - A Claude build or an epic coordinator under a board coordinator still opens in the project's session.
    - A build stored on the `board` server keeps its own window. If it shared the coordinator's window, `open/3` would replace that window's `@foreman-session` tag with the build's id, and the board would lose the coordinator.
  - **Different sockets:** when the board socket and the default socket are different tmux servers, the existing socket check stops the lookup. The build keeps its own window, because it cannot share a window with a coordinator on another server.
  - No new stored field and no migration.
- **fm-eww.6: a restart clears the stored pane id** (`lib/foreman/agent_sessions.ex:303`, `:1127-1145`)
  - `end_in_restart/2` clears `pane_id` in the same `Repo.update!` that ends the row (new `forget_pane: true` option on `step/3`). That is not a second write to the session row, so the restart pass adds nothing to the 40P01 deadlock risk.
  - `RestartBatches.start_row/3` still calls `forget_restart_pane/1`, for rows that ended in a restart before this change. I only changed its doc (`lib/foreman/restart_batches.ex:222-224`).
- **fm-eww.8: the model text in the banner** (`lib/foreman_web/components/restart_banner.ex:120-126`, `:172-176`)
  - The text and its tooltip show "harness · model" when the model is known, else the harness alone.
  - The board starts the main coordinator with no `--model` (`SessionTmux.wrapper/3`), so it does not know that model. Recording it from hooks would need a new write to the session row, so the text is left out instead.
  - The span has a new id, `restart-agent-<session id>`, for tests and the walkthrough.

## Evidence for each acceptance line

**fm-eww.7**
- *A Pi build resumed while its board-started coordinator is live opens in that coordinator window.*
  - `test/foreman/session_resume_test.exs:983`, on a scratch tmux server with stub `claude` and `pi`:
    - The main coordinator is started by `Sessions.launch_coordinator(:fresh)`, the "Start main coordinator" path. The test asserts that its row has `pane_id: nil`.
    - One build resumes by the single Resume (`SessionResume.resume/2`). Another resumes by the banner's launcher (`RestartResume.launch/1`, after `RestartBatches.restart/3`).
    - Both panes are in the coordinator's window, with `@build` set. The window still has the coordinator's `@foreman-session` tag.
  - Unit tests with a stand-in tmux:
    - the tagged window gets the split: `:394`;
    - the planning session's current window wins over an older tagged one: `:410`;
    - another tmux server keeps today's placement: `:437`;
    - a coordinator that is not live keeps today's placement: `:450`;
    - a Claude build and a board-server build keep today's placement: `:462`.
  - On a scratch server: a coordinator that is not live keeps today's placement (`:1012`).
  - **Real run on the preview** (`evidence/base-panes.txt`, `evidence/after-panes.txt`, `evidence/record-panes.txt`):
    - Base, after Resume: `foreman:1 @3 %3 demo-build` is a window of its own.
    - This branch, after Resume: `coordinator:0 @1 %3 … @build=demo-build @foreman-session=<coordinator id>`, a pane in the coordinator's window.
    - The pane shows `Bifrost · pinned gpt-6-astra`, so the model resume ran.
- *Test with a coordinator row made by the board launch path, not a seeded pane id.*
  - `session_resume_test.exs:983` and `:1012`, through the `board_launch/1` helper (`:953`).
  - The preview seed (`evidence/seed.exs`) starts the coordinator with the same function. Its output shows `pane_id=nil model=nil`.

**fm-eww.6**
- *A session ended by a restart has no stored pane id.*
  - `test/foreman/restart_resume_test.exs:396`.
  - The preview's restart table shows an empty `pane_id` for all three rows (`evidence/seed-after.log`). On the base it shows `%2`/`%3` (`evidence/seed-base.log`).
- *Test: after a restart where a new pane gets the same id, the single Resume starts the session.*
  - `session_resume_test.exs:1027`, on a scratch server: the row's pane id is a live pane's id on the server; then a restart and a single Resume.
  - On the base this test fails at the resume (`{:error, :still_open}`); here it starts the stub `pi`.
  - The old fm-eww.4 test was split into `:396` and `:402`; `:402` keeps the banner's clear for rows that ended before this change.

**fm-eww.8**
- *The banner shows the model of a board-started main coordinator, or leaves the model text out when it is not known.*
  - `test/foreman_web/live/restart_banner_live_test.exs:299`: the row is made by `Sessions.prepare_coordinator/2`. Its text and title are exactly "claude"; an epic row reads "claude · claude-opus-5-5"; no "model unknown" is on the page.
  - Screenshots below.

**Red on the base:** with only `lib/` stashed, 5 of the new tests fail (`:394`, `:983`, `:1027`, `restart_resume_test.exs:396`, `restart_banner_live_test.exs:299`). The tests at `:437`, `:450`, `:462` and `:1012` pass on the base too: they check that today's placement does not change.

## Screenshots

`verify ui` with `--viewport` and `--local-storage phx:theme=light|dark`, 6 cells per state. `--matrix` sets `data-theme=ihs-dark`, which this app does not read, so its "dark" shots were light. All 12 runs exit 0, clean, with `#restart-banner` present. Run folders are in `evidence/shots.tsv`.
- **Before** (base): `evidence/before-contact.png`, runs `~/.cache/verify/runs/20261207-113458-ui` … `20261207-113510-ui`. The coordinator row reads "claude · model unknown" in all six.
- **After:** `evidence/after-contact.png`, runs `20261207-113648-ui` … `-113700-ui`. The coordinator row reads "claude"; demo-epic reads "claude · claude-sonnet-5-5"; demo-build reads "pi · openai-codex/gpt-6-astra".
- I looked at both contact sheets: 1440x900, 820x1180 and 390x844, light and dark. Nothing overlaps or is cut off, and the dark cells are dark.
- After the Resume: `evidence/base-after-resume.png` and `evidence/after-resume.png` ("3 resumed, 0 not resumed.").

## Try it

- **URL:** http://localhost:4840/sessions (the banner is offered now: 3 rows, "Resume 3 sessions").
- **Preview:** PID 81054 (beam.smp, `mix phx.server` from this worktree, `FOREMAN_ROLE=all`), started Mon Dec 7 11:35:57 2026.
  - Its watchers are PID 81226 (tailwind) and PID 81227 (esbuild), both started 11:35:59.
  - Environment: `/private/tmp/recovery-fixes/preview/preview-env` (copy in `evidence/preview-env`). Log: `/private/tmp/recovery-fixes/preview/logs/after-server.log`.
- **Scratch tmux server:** `tmux -L recovery-fixes-scratch`, PID 25122, started Mon Dec 7 11:46:50 2026.
  - Both board sockets point at it, and it is fine to kill it.
  - It was started with `SHELL=/bin/sh` and the stub bin first on PATH, so `$SHELL -ilc` reads no rc file and the panes cannot reach the live board.
- **Stubs:** `/private/tmp/recovery-fixes/preview/bin/{claude,pi,foreman}`. `claude` and `pi` run the fm-eww.4 `stub.js` under node; it never calls a model. The `foreman` stub only logs.
- **Database:** `foreman_recovery_fixes_preview`. Config dir: `/private/tmp/recovery-fixes/preview/config` (`board.os_notifications = false`).
- **Seed:** run `/private/tmp/recovery-fixes/preview/seed.sh` from the worktree while the preview runs. It does four things:
  1. Restarts the scratch server and closes old batches and rows.
  2. Starts the main coordinator by `Sessions.launch_coordinator(:fresh)`, an epic coordinator `demo-epic` with a model, and a Pi build `demo-build` split into the coordinator's window.
  3. Kills the scratch server, then starts it again with only a `hold` pane.
  4. Prints the offered batch.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.7/walkthrough.json`, 5 steps: the banner row text, Resume, the coordinators first, the build, and Dismiss.
- **Record result:**
  - `check`: valid, 5 steps.
  - `record`: exit 0, all checks passed (`evidence/record-4.log`).
  - Three earlier recordings failed and are kept:
    - `walkthrough/`: the panel covered Resume;
    - `walkthrough-2/` and `walkthrough-3/`: one step waited longer than the 5 s limit for the done line.
- **Video:** `evidence/walkthrough-4/page@57ae8805a285d22f782b34309336c166.webm` (16.4 s).
  - I looked at its frames in `evidence/walkthrough-4/contact.png`: "claude" row → Resuming 1 of 3 → rows Resumed → "3 resumed, 0 not resumed." → the tree after Dismiss.
  - The panes after the recording are in `evidence/record-panes.txt` (demo-build is in the coordinator's window).
  - A replay uses up the batch, so run the seed again before the next one.
- **Processes I stopped, by PID only:** the base preview, PID 70978 (beam.smp, started 11:33:09). Its tailwind watcher, PID 71202, had already exited.
- **Earlier scratch servers:** each `seed.sh` run ended the previous one with `kill-server` on `recovery-fixes-scratch` only. The test servers were removed by `Foreman.TestTmux`.
- No command touched the default server, `-L foreman` or `-L board`.

## Review (against f7c2a80, run by me, one axis at a time)

**Standards**
- *Important, fixed:* the first version gave `step/3` a general `:changes` option. That would let a caller set any field, including `state`, outside the lifecycle machine. It is now the narrow `forget_pane: true`.
- *Minor, left:* two short comments explain conditions the code cannot show (why only a Pi build on the default server; why the model text is left out). I kept them.
- No ad hoc status field; the lifecycle still owns the end (`:pane_gone`).

**Spec**
- fm-eww.7, fm-eww.6 and fm-eww.8: each acceptance line is covered above.
- Decision 20 now holds for a board-started coordinator. No other placement changed; the tests at `:437`, `:450`, `:462` and `:1012` pin that.
- Nothing was added beyond the tickets except `AgentSessions.board_window/1`, which `target/1` now reuses.

**Risk** (where a real agent pane opens; a write to the session row)
- *Important, fixed:* without the window filter, the lookup could split into an older window of the same conversation, because `previous_windows` keep the tag. Now the planning session's current window wins (`:410`).
- *Important, fixed:* a build stored on `board` splitting into the coordinator's window would replace the window's `@foreman-session` tag (`open/3`). The lookup now excludes such builds (`:462`). The scratch test at `:983` checks that the tag is still the coordinator's after two resumes.
- **Safety fact for the pane:** the lookup runs only when the parent row is live, has no pane id, is on `board`, and the build is a Pi build on `default` on the same socket. Proof level 4: tests that fail loudly at `:983`, `:437`, `:450`, `:462`. Level 5: the real preview run.
- **Safety fact for the session row:** the pane id is cleared in the one update that ends the row (`agent_sessions.ex:288-304`). No new write was added to the status tick. Proof level 3: the cited line.
  - Readers of `pane_id` on ended rows: `SessionLaunch.open/3` (`:still_open`), `sync_planning/2` (`opts[:pane] || row.pane_id`, which no longer keeps an old server's id), and the session page's "Pane" field. That field is now empty for a restart-ended row. I found no reader that needs the old id.
- *Left open:* rows that ended in a restart before this change keep their pane id for the single Resume. The banner still clears them. A one-off data migration could clear them; I did not add one.

## Other open items

- `mix foreman.hygiene` fails with `operator_path: 1` on the base too. The cause is the tracked `tickets/fm-4sj.md` at f7c2a80, so `mix precommit` stops there. I ran the other precommit steps by hand (below). This is not from this branch; it needs a ticket.
- `verify ui --matrix` sets `data-theme=ihs-dark`/`ihs-light`, which this app does not read, so its dark shots are light. Use `--local-storage phx:theme=dark` per cell, as fm-eww.4 did. Suggested: a ticket for the verify tool.
- The board still does not know the model of a coordinator it starts (it passes no `--model`). A later change could read it from a hook payload, but that is a new write to the session row.
- The OTP check: the repo has no `.tool-versions`. OTP 29 ran (the global asdf file says erlang 27).

## Final gate

- `MIX_ENV=test mix compile --warnings-as-errors --force`: no warnings.
- `mix format --check-formatted`: exit 0.
- `python3 -B -m unittest discover -s test/scripts`: 24 tests OK. Log: `evidence/gate-steps.log`.
- `mix foreman.hygiene`: fails on the base file `tickets/fm-4sj.md`, same as the base (`evidence/precommit.log`).
- `mix test --max-cases 4`: 6 properties, 2605 tests, 27 failures (`evidence/final-test.log`).
  - Base: 2595 tests, 27 failures (`evidence/base-test.log`).
  - `comm -3` of the failure list against the base list and against `/private/tmp/main-health/a.txt`: empty for both (`evidence/final-fail.txt`, `evidence/base-fail-norm.txt`).
- Touched suites (`session_resume_test`, `restart_resume_test`, `restart_banner_live_test`, `agent_sessions_test`, `tmux_restart_test`, `restart_batches_test`): 0 failures.
