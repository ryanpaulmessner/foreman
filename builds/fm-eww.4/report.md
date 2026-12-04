# fm-eww.4: Resume from the banner

Worktree `foreman-worktrees/restart-resume`, branch `feat/restart-resume`, base `34cc8a5`. Nothing is committed or pushed, and no ticket was changed. Evidence is in `builds/fm-eww.4/evidence/`.

## What changed

**Runner** (`lib/foreman/restart_resume.ex`, new; started in the worker role next to the session monitor in `lib/foreman/role.ex`)
- A GenServer that looks at the batch in state `resuming` every second. Resume on the page also wakes it.
- Each pass reads only stored state:
  - When a row is `starting`, the pure `outcome/4` decides what happens:
    - `resumed`: the start returned and the session left "starting".
    - `not_resumed`: the start failed, or the session is dead and no start is running (the board restarted before the start finished).
    - `unconfirmed`: 60 s passed, or Pi did not show the model as pinned.
    - A tmux error never fails a row by itself. The row waits for the 60 s rule.
  - When no row is `starting`, it takes the next checked `waiting` row in batch order (main coordinator, other coordinators, builds). If the session already runs, the row is skipped. If not, the row is stored as `starting` with `started_at`, and only then launched. The launch waits until 2 s after the row before it started.
  - When no checked row is waiting, the batch is `done`.
- The launch runs in a task, so the 60 s rule holds while it runs. A pass that raises is logged and tried again on the next tick.
- The 2 s, 60 s and tick times are set in `config :foreman, :restart_resume`. The clock and the launcher can be replaced (test options).
- The start itself is the single Resume, `SessionResume.resume/2`, unchanged, with the session page's options. For a Pi build with a stored model it uses the existing model-resume steps unchanged: `model_resume: true` (passes `--model <stored>`), then `SessionLaunch.activate_model/2` (`/bifrost pin`, check `Bifrost · pinned`, then `continue`). This ticket adds no second way to start a session.

**Stored batch** (`lib/foreman/restart_batches.ex`)
- New functions: `resume/1`, `resuming/0`, `start_row/3`, `skip_row/2`, `finish_row/4` and `settle/1`. Each one locks the batch row and steps the machines.
- `start_row/3` refuses in four cases: the batch is not resuming, a row is already starting, the row is unchecked, or the row is not waiting.
- `start_row/3` also clears the old pane id of a session that ended in a restart (`AgentSessions.forget_restart_pane/1`). A new server numbers its panes from `%0` again, so without this the single Resume refuses with `:still_open`. The real run hit this case: the new server's `%0` had the same id as demo-main's old pane.

**Machines** (docs regenerated in `docs/machines/restart_batch.md` and `docs/machines/restart_batch_row.md`)
- `RestartBatch`: `resume` has a new guard, `any_checked?`. Resume with nothing checked starts nothing.
- `RestartBatchRow`: new observed event `pin_unconfirmed` (starting → unconfirmed).

**Migration** `priv/repo/migrations/20261204193239_add_started_at_to_restart_batch_rows.exs`
- Adds a nullable `restart_batch_rows.started_at` and a partial unique index: at most one `starting` row per batch.
- It is reversible. The code before it never writes `starting` and does not select the column.

**Banner** (`lib/foreman_web/components/restart_banner.ex`; 10 lines in `sessions_live.ex` for the `restart-resume` event)
- Offered: Resume is on when one or more rows are checked. The "Off for now" line is gone.
- Resuming:
  - Only the chosen (checked) rows stay. They have no checkboxes.
  - Each row has a state dot and its result: "Waiting", "Starting…", "Resumed", "Not resumed: <reason>", "Started, not confirmed" and "Skipped: already running".
  - "Resuming <i> of <k>…" takes the place of the buttons, and there is no Dismiss.
- Done:
  - The line reads "<k> resumed, <m> not resumed.". It adds "<s> skipped" and "<u> not confirmed" only when they are not 0.
  - Dismiss is there.
- "What it was doing" is hidden after the press, because a resumed session no longer has it.
- No app.css change.

## Acceptance evidence

| Ticket line | Evidence |
|---|---|
| Nothing starts before the button is pressed | `test/foreman/restart_resume_test.exs:164` (ticks for 1 h, no launch); property `test/foreman/restart_resume_property_test.exs:39` (every launch checks that its row is starting in a resuming batch). Machine guard `test/foreman/restart_batches_test.exs:181`. Real run: `evidence/real-run-1.log`, where tmux still has only `hold` 20 s after the restart and before the press. |
| Order main → coordinators → builds; never two starting; next on left-starting / failed / 60 s, and ≥ 2 s after | `restart_resume_test.exs:188` (all four rules, fake clock), `:244` (failed), `:280` (60 s); the property checks one starting row and the kind order after every step; DB index `restart_resume_test.exs:572`. Real run 1: start times 14:49:29 (main), 14:49:31 (epic), 14:49:34 (build-1). |
| Unchecked never starts; already live is "Skipped: already running" | `restart_resume_test.exs:188` (d-off stays waiting), `:260` (skipped); property (an unchecked row never has `started_at`). Real run 1: demo-build-2 is unchecked and never started. |
| Pi build on its stored model, shown as pinned (existing path) | `restart_resume_test.exs:465`: the launch line has `--model openai-codex/gpt-6-astra --session-id …`, `/bifrost pin` was typed, and the footer is pinned. `:482`: the Claude command line has no model-resume additions. Real run 1: the pane `%3` of demo-build-1 shows `Bifrost · pinned gpt-6-astra` and `> continue`, in the epic's window, tagged `@build=demo-build-1`. |
| A failed coordinator does not stop its builds | `restart_resume_test.exs:244` |
| Board restart in the middle: the rows left resume, no session has two panes, a starting row is not started again | `restart_resume_test.exs:330`, `:347` and `:357`; the property fails on the mutation "a board restart puts a starting row back to waiting" (`evidence/red-property-mutations.log`). Real run 2 (`evidence/real-run-2.log`): the board was stopped by PID while demo-epic was `starting`. The new board marked it resumed without a second start, then started build-1 and build-2. Each session has one pane. |
| A second tmux restart during or after a resume closes the batch as interrupted and offers a new one | `restart_resume_test.exs:373` (nothing more starts), `restart_banner_live_test.exs:279` (the page shows the new offered batch), `restart_batches_test.exs:140` (after done). Real run 3 (`evidence/real-run-3.log`): batch 7 became interrupted, batch 8 was offered, nothing started after that, and only `hold` was open. |
| Done line with the counts; Dismiss closes it | `restart_banner_live_test.exs:238` and `:271` |
| `verify ui` of resuming and done at 1440 and 820, light and dark | Table below; 390 was also taken. |
| (LiveView) Resume press, rows and copy | `restart_banner_live_test.exs:183`, `:206` and `:215` |

Test-first evidence:
- `evidence/red-banner.log`: 7 of 13 banner tests failed before the banner change.
- `evidence/red-mutations.log`: each runner rule mutated, and its test failed.
- `evidence/red-property-mutations.log`: the property test caught 3 mutations: a start before the press, an unchecked row starting, and a second start after a board restart.
- `evidence/red-review-risk.log`: the two Risk fixes; each test failed without its fix.
- The runner itself was drafted before its tests. The mutation logs show that each test catches its rule.

## UI evidence

Every run is `verify ui /sessions --base-url http://localhost:4830 --viewport <size> --local-storage phx:theme=<theme> --expect <selector>`. Folders are in `~/.cache/verify/runs/`. All 24 runs exited 0, with 0 console, page, network and LiveView errors. The full list is in `evidence/shots.tsv`.

The seeded states come from `evidence/seed.exs`, run with the preview in `FOREMAN_ROLE=web`, so the runner does not start the seeded rows. Columns, in order: 1440 light, 1440 dark, 820 light, 820 dark, 390 light, 390 dark.

| State | 1440 L | 1440 D | 820 L | 820 D | 390 L | 390 D |
|---|---|---|---|---|---|---|
| Before (base code, same resuming data) | 20261204-144448-ui-1 | -144451-ui | -144453-ui | -144455-ui | -144458-ui | -144500-ui |
| Resuming: waiting, starting, resumed, failed, skipped | 20261204-145600-ui | -145602-ui | -145605-ui | -145607-ui | -145610-ui | -145612-ui |
| Done, with the counts | 20261204-145616-ui | -145619-ui | -145621-ui | -145623-ui | -145626-ui | -145628-ui |
| Interrupted, with the new batch offered | 20261204-145632-ui | -145635-ui | -145637-ui | -145640-ui | -145642-ui | -145644-ui |

I looked at every image through the contact sheets `evidence/before-resuming-contact.png` and `evidence/after-{resuming,done,interrupted}-contact.png`, and at full size for 1440 light, 820 dark and 390 light/dark.
- The before shots show the base banner with a resuming batch: checkboxes, and Resume greyed out.
- On the first pass the done line ran out of the panel at 390, because of `whitespace-nowrap`. I fixed it and took the shots again; the table has the new runs.
- The state dots are visible in both themes.
- At 820 and 390 each row takes two lines, as the design pack accepted.

`verify css-tokens` (run `20261204-145659-css-tokens`) gave one false positive: `waiting`, which is a string value and not a class.

## Review (`evidence/review.md`)

- **Standards**
  - Important, fixed: the runner's start-status cascade is now a pure, tested `RestartResume.outcome/4`.
  - Minor, fixed: an unused argument, and a test that took the context only to discard it.
  - Minor, left: the banner reads the stored state string to choose what to draw. It decides no transition.
- **Spec**: every line has evidence. These are my calls, for you to see:
  1. The done line adds skipped and not confirmed only when they are not 0.
  2. A Pi build gets `continue` after the pin. The existing model-resume steps do this, used unchanged. A single Resume of a Pi build sends no message.
  3. A failed pin reads "Started, not confirmed: Pi did not show the model as pinned."
  4. After a second tmux restart, the new batch has only the sessions that ended in that restart, as the spec table says. Rows of the interrupted batch that were still waiting are not carried over; those sessions keep their own Resume.
  5. "What it was doing" is hidden after the press.
- **Risk**
  - Safety fact: a row is stored as starting before its launch, under the batch lock, and nothing moves it back to waiting. Proof level 5: the property mutation and the real board restart.
  - Important, fixed: a pass that raised crashed the runner. A crash loop (for example with the database down) could stop the board's supervisor. The pass now logs and retries on the next tick.
  - Important, fixed: a start that answered after the 60 s rule was stored again.
  - Minor, left: a board stop in the ~100 ms between the pane opening and the commit leaves the pane open and the row ended. The single Resume has the same window.
  - Minor, left: a theoretical deadlock between a hand Resume, a tmux restart and the runner at the same moment. Postgres aborts one, and both retry.
- No Critical or Important finding is open.

## Try it

- **URL:** http://localhost:4830/sessions
- **Preview PID 41874**, started Fri Dec 4 15:08:13 2026.
  - It runs `mix phx.server` from this worktree with `FOREMAN_ROLE=all` and no `PREVIEW`, so the runner really resumes. Every tmux call goes to the scratch socket, and the agents are stubs.
  - Environment file: `/private/tmp/restart-resume/preview-env`. Log: `/private/tmp/restart-resume/logs/preview-server-final.log`.
  - In that environment `FOREMAN_URL` points at the preview, so a stub pane's `foreman` call cannot reach the live board. A stub `foreman` is also first on PATH.
- **Scratch tmux server** `tmux -L restart-resume-scratch`: **PID 45649**, started Fri Dec 4 15:08:50 2026. Both board sockets point at it, and killing it is fine.
- **Stub agents:** `/private/tmp/restart-resume/bin/{claude,pi}` run `/private/tmp/restart-resume/stub.js` under node. The stub draws a prompt box and a footer, echoes keys, and answers `/bifrost pin` as Pi does. It never calls a model.
- **Database:** `foreman_restart_resume_preview`. Config dir: `/private/tmp/restart-resume/config` (empty).
- **Seed** (real detection), run from the worktree while the preview runs: `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/evidence/try-it-seed.sh`. It does four things:
  1. Closes the open batch.
  2. Starts 6 stub sessions on the scratch server: main coordinator, epic coordinator, two Pi builds, a Pi build on a paid model, and one with no conversation id.
  3. Registers them.
  4. Kills the scratch server, starts it again and prints the offered batch.

  The preview is in that state now: 6 rows, Resume 4 sessions. Seeded banner states: `STATE=resuming|done|interrupted|offered mix run evidence/seed.exs` with `FOREMAN_ROLE=web` (it refuses any other database).
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/walkthrough.json`, 7 steps:
  1. Open the banner, with Resume on.
  2. See that nothing has started.
  3. Uncheck demo-build-2.
  4. Press Resume.
  5. The coordinators resume first, one at a time.
  6. The Pi build resumes, and the done line shows.
  7. Dismiss.
- **Record result:** `check` passed (7 steps). `record` exited 0 with all 7 checks passing (`evidence/try-it-record.log`). The recording uses up the seeded batch, so run the seed again before a replay.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/evidence/try-it-2/page@56296a879ca014f76cf22650522489e6.webm` (19.3 s). I looked at its frames in `evidence/try-it-2/contact.png`: the rows go Starting… → Resumed one at a time, the line goes from "Resuming 1 of 3…" to "3 resumed, 0 not resumed.", and Dismiss works. `evidence/try-it/` holds a first recording, made before the panel was moved left. It passed too, but the panel covered the results column.
- **Processes I stopped, by PID only:**
  - Base preview: PID 77783, started 14:43:52.
  - Web previews: PID 86938 (started 14:45:36) and PID 44410 (started 14:55:42).
  - All-role previews: PID 98333 (started 14:48:10, stopped on purpose in real run 2) and PID 20418 (started 14:51:16).
  - The `kill-server` calls were on my scratch socket only.

## Other open items and new work

- Suggested follow-up (not done, it would change the single Resume): the single Resume of a session that ended in a restart can still refuse with "Its old pane is still open", because the stored pane id can be listed again on the new server. The banner clears it before its own start. Clearing it in `AgentSessions.end_in_restart/2` would fix both.
- For you to decide: whether a Pi build resumed from the banner should get `continue` (today's model-resume steps send it) or no first message, as a single Resume does.
- The rows of an interrupted batch that were still waiting are not offered again (spec table). Ryan resumes them by hand from Show ended.

## Gate

- Base, before any change: `5 properties, 2488 tests, 27 failures` (`evidence/base-test.log`, `base-failures.txt`, equal to `/private/tmp/main-health/a.txt`).
- Final: `6 properties, 2513 tests, 27 failures` (`evidence/final-test.log`). `comm -3 base-failures.txt final-failures.txt` prints nothing, and the same comparison against `/private/tmp/main-health/a.txt` prints nothing.
- Touched suites (`evidence/final-touched.log`): `5 properties, 233 tests, 0 failures`. They are the new runner, property and banner tests, plus restart_batches, tmux_restart, sessions_live, fsm_docs, fsm_machines, session_resume, session_model_resume, session_lifecycle_context and session_status_monitor.
- `mix precommit --max-cases 4` stops at `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit.log`). The base gives the same result with my changes stashed (`evidence/gate-steps.log`). The steps after it pass on their own: `compile --warnings-as-errors --force`, `format --check-formatted`, Python scripts (24 OK) and `git diff --check` (`evidence/gate-steps.log`).
- Migration down and up on the preview DB: `evidence/migration-down-up.log`.
