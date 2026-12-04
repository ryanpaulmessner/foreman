# fm-eww.3: detect a restart and show the banner

Worktree `foreman-worktrees/restart-banner`, branch `feat/restart-banner`, base `fe9f730`. Nothing is committed or pushed, and no ticket was changed. Nothing starts or resumes a session from the banner.

## What changed

**Detection** (`lib/foreman/tmux_restart.ex`, `lib/foreman/sessions.ex:482`)
- The monitor tick now reads both listings first: the external `list-panes` and the board `list-windows` (when board sessions exist). Both formats now include `#{start_time}`. Parsing is in `session_targets.ex` and `session_tmux.ex`. The registry and the board steps use the same listings, so a tick sends **no extra tmux command**.
- For each socket the rule is:
  - The start time is later than the stored one (`Foreman.TmuxServers`, new table `tmux_servers`): every live row on that socket that was claimed before the server started ends with reason `restart`. This includes a row whose old pane id is listed again.
  - No server and 2 or more live rows: they end with reason `restart`.
  - No server and 1 row: the usual step ends it as `pane_gone`.
  - A tmux error or a garbled listing: nothing ends and nothing is stored.
- Live rows are read before the listing (`SessionRegistry.read/0`, `TmuxRestart.live_rows/0`), so a session claimed while tmux is being read is never ended.
- A board row is skipped when its tagged window is on the new server: its own launch or resume started that server. A board session that has no window yet is not counted.
- An ended row goes through the lifecycle `pane_gone` with `end_reason: "restart"` and keeps its `ended_from`. This is `AgentSessions.end_in_restart/2`, with a new `:end_reason` option in `step`. No transitions were changed.

**Batch** (`lib/foreman/restart_batches.ex`)
- Two declared machines: `Foreman.RestartBatch` (none, offered, resuming, done, dismissed, expired, interrupted) and `Foreman.RestartBatchRow` (waiting, starting, resumed, not_resumed, unconfirmed, skipped). This ticket runs `restart`, `check`, `dismiss`, `expire` and `offer`. The other events are declared for the next ticket and no code calls them. Docs: `docs/machines/restart_batch.md`, `docs/machines/restart_batch_row.md`.
- One transaction ends the rows and adds them to the open batch. A second restart while a batch is offered adds its rows to that batch. A restart while a batch is resuming or done closes that batch as interrupted and offers a new one. A partial unique index allows at most one open batch.
- Default checks are stored on each row:
  - Cannot resume: no checkbox, result `not_resumed`, and the reason text from `SessionControls.resume_reason/1`.
  - A Pi session on `(anthropic/)claude-opus-*` (`paid_model?/1`): not checked, "not checked: paid model".
  - Idle for more than 24 h before the restart: not checked.
  - Everything else is checked.
- `current/1` closes an unused batch 24 h after the restart. A done batch becomes dismissed after 24 h. Expired pins are pruned the same way when they are read.
- Migration `priv/repo/migrations/20261204164341_add_restart_batches.exs` adds three tables and is reversible. The code before it never reads them.

**Banner** (`lib/foreman_web/components/restart_banner.ex`, 3 lines and 2 events in `sessions_live.ex`)
- On the Sessions page only, above the lists. It renders nothing when no batch is open, so the rows do not move.
- Header: "<n> sessions ended when tmux restarted, <time>." The time uses the shared timestamp.
- One row per session: checkbox, name, kind, agent · model, ticket, what it was doing, and a note.
- Buttons: Resume (off), with "Off for now: use Resume on each session.", and Dismiss. When nothing can resume, the header adds "None of them can resume." and there is no Resume button.
- On wide screens the rows use columns (Tailwind `xl:`). Below that each row takes two lines. No app.css changes.

## Acceptance evidence

| Ticket line | Evidence |
|---|---|
| New start time ends every live row on that socket with reason restart, also a re-listed pane | `test/foreman/tmux_restart_test.exs:71`, board socket `:256`. Claimed-later rows are kept (`:95`); a launch that started the server is kept (`:238`). Real run: `evidence/detect-real.log`. Panes `%0`–`%3` were listed again on the new server, and every row ended `restart`. |
| No server and ≥2 live: restart and one batch. One: pane gone, no batch. tmux error: nothing ends, no batch | `tmux_restart_test.exs:108`, `:119`, `:138`. Also a pane closed while its server lives: `:127`. Claim during the listing: `:177`. A board launch with no window yet: `:246`. |
| Banner rows (name, kind, agent and model, ticket, what it was doing), default checks, cannot-resume row with the existing reason | `test/foreman/restart_batches_test.exs:45` (every check rule), `test/foreman_web/live/restart_banner_live_test.exs:41` and `:96` |
| Dismiss closes it; sessions keep their own Resume. An unused batch closes after 24 h (fake clock) | `restart_batches_test.exs:151` and `:160`; `restart_banner_live_test.exs:155` (Dismiss, Show ended still lists the session, Resume button off) |
| A second restart while offered joins that batch. At most one batch open | `tmux_restart_test.exs:151`, `restart_batches_test.exs:122` (the DB index rejects a second open batch) and `:140` (interrupted) |
| Stored: a board restart shows the same banner with the same checks | `restart_batches_test.exs:102`; `restart_banner_live_test.exs:96` (a check, then a fresh mount shows it) |
| `verify ui` of offered, nothing can resume, nothing checked at 1440 and 820, light and dark | Table below. 390 was also taken. All 36 runs are clean. |
| Machine rows of the state table | `restart_batches_test.exs:181` (batch), `:212` (row) |
| Detection adds at most one command per socket per tick | It adds **0**. `tmux_restart_test.exs:168` counts 1 command in a restart tick. The exact-count tests in `session_status_monitor_test.exs` (`:77`, `:191`, `:455`) pass unchanged. |

Test-first: `evidence/red-detection.log` (9 of 10 detection tests failed before any code), `evidence/red-banner.log` (5 of 6 banner tests failed with the banner removed) and `evidence/red-review-risk.log` (3 tests for the review findings failed first).

## UI evidence

Every run is `verify ui /sessions --base-url http://localhost:4827 --viewport <size> --local-storage phx:theme=<theme>`, with `--expect '#restart-banner'` (or `'#all-sessions'` for before and no-batch). Folders are under `~/.cache/verify/runs/`. Every run has 0 console, page, network and LiveView errors. I looked at every image, using the contact sheets in `evidence/` (`before-contact.png`, `after-<state>-contact.png`, in the order 1440 light/dark, 820 light/dark, 390 light/dark).

| State | 1440 light | 1440 dark | 820 light | 820 dark | 390 light | 390 dark |
|---|---|---|---|---|---|---|
| Before (base code, same data: 5 ended rows, no banner) | 20261204-115317-ui | -115319 | -115322 | -115324 | -115326 | -115329 |
| Offered, mixed (checked, idle >24 h, paid, no checkbox) | 20261204-115630-ui | -115634 | -115637 | -115641 | -115644 | -115648 |
| Nothing can resume | 20261204-115705-ui | -115709 | -115712 | -115716 | -115719 | -115722 |
| Nothing checked ("Resume 0 sessions", off) | 20261204-115730-ui | -115733 | -115736 | -115740 | -115743 | -115746 |
| No batch (layout same as before) | 20261204-115804-ui | -115807 | -115810 | -115813 | -115817 | -115820 |
| Real detection (scratch kill-server) | 20261204-120230-ui | -120234 | -120237 | -120241 | -120244 | -120248 |

What I saw: at 1440 the rows sit in columns. At 820 and 390 each row takes two lines, as the design pack accepted, and long names truncate with the full name on hover. The cannot-resume reason has a warning icon and normal text colour, after the first pass showed yellow text with low contrast on light. The off Resume button is visibly greyed out in both themes. The Risk fixes made after these screenshots did not change the component's markup.

`verify css-tokens --tailwind _build/tailwind-macos-arm64-4.1.12`: one false positive, `not_resumed`. It is a string value, not a class (see review).

## Gate

- Base, before any change: `5 properties, 2330 tests, 27 failures` (`evidence/base-test.log`, `base-failures.txt`).
- Final: `5 properties, 2360 tests, 27 failures` (`evidence/final-test.log`). `comm -3 base-failures.txt final-failures.txt` prints nothing. The same comparison against `/private/tmp/main-health/a.txt` also prints nothing.
- Touched suites (`evidence/final-touched.log`): `4 properties, 156 tests, 0 failures`. They are the new detection, batch and banner tests, plus sessions_live, session_status_monitor, session_lifecycle_context, session_targets, fsm_docs and fsm_machines.
- Flaky suites rerun alone (`evidence/flake-reruns.log`): `17 tests, 0 failures`.
- `mix precommit --max-cases 4` stops at `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit.log`). The base gives the same result when run with my changes stashed, and none of my files contains an operator path. The steps after it pass on their own (`evidence/gate-steps.log`): `compile --warnings-as-errors`, `format --check-formatted`, Python scripts (24 OK) and `git diff --check`.
- Migration up, down, up on the preview DB: `evidence/migration-up-down-up.log`.

## Review (`evidence/review.md`)

- **Standards:** one Minor fixed (renamed `SessionTargets.unix/1` to `start_time/1`). One Minor left open: the socket name for a row is worked out in three places; merging them would touch shared files. The state-machine rule holds, and no ad hoc status field was added.
- **Spec:** every acceptance line has evidence. Scope note: a restart while a batch is resuming or done closes it as interrupted, using the declared machine row, so the one-open-batch rule holds. Two spec details were my calls: the idle check covers the `idle` state only, and "paid model" is Pi on Claude Opus, written in code (not config).
- **Risk:** four Important findings, all fixed test-first:
  1. Reading the listing first had weakened the "claimed while listing" guard.
  2. A board launch that starts a new server could end its own fresh row.
  3. A board session with no window yet counted toward a no-server restart.
  4. Rows ended in a restart were still observed and captured on reused panes.
- **Open Minor:** the restart transaction takes several session-name locks, sorted. In a rare deadlock the monitor process restarts and tries again on the next tick. Also, the first tick after a deploy only stores the start time.
- No Critical or Important finding is open.

## Try it

- **URL:** http://localhost:4827/sessions
- **Preview PID 30736**, started Fri Dec 4 11:54:04 2026. It runs `mix phx.server` from this worktree with `FOREMAN_ROLE=all PREVIEW=1 FOREMAN_PREVIEW_READERS=1`, so the monitor runs and outside writes are refused. Log: `evidence/preview-server.log`.
- **Scratch tmux server** `tmux -L restart-banner-scratch`: **PID 69366**, started Fri Dec 4 12:18:42 2026. Both board sockets point at it. It is my scratch server, and killing it is fine.
- Stopped: the base preview, PID 25254 (started 11:52:46), stopped by PID after the before screenshots.
- **Database:** `foreman_restart_banner_preview`. Config dir `/private/tmp/restart-banner/config` (empty). Stub `claude` and `pi` come first on PATH. Pi sessions dir `/private/tmp/restart-banner/pi-sessions`. Environment file: `/private/tmp/restart-banner/preview-env`.
- **Seed** (real detection; run from the worktree while the preview runs): `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/evidence/try-it-seed.sh`. It does three things:
  1. Dismisses the open batch.
  2. Starts 5 sessions on the scratch server: a coordinator, two builds, a build on a paid model, and one with no conversation id.
  3. Waits a tick, kills the scratch server, starts it again, and prints the stored batch.
  The banner was up within 2 s of the kill: 5 rows, 3 checked, the paid build not checked, and one row with "The board has no conversation id for it." (`evidence/try-it-seed-final.log`). The preview is left in this state.
- Banner states with seeded data: `STATE=mixed|none_can|none_checked|empty FOREMAN_ROLE=web FOREMAN_PREVIEW_READERS=0 mix run evidence/seed.exs` after `source /private/tmp/restart-banner/preview-env`. It refuses any other database.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/walkthrough.json`, 7 steps: banner, default checks, cannot-resume row, uncheck a build, Resume off, Dismiss, Show ended.
- **Record result:** `check` passed and `record` exited 0, with all 7 checks passing (`evidence/try-it-record.log`).
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/evidence/try-it/page@90824b34c069e7706e9630c319414a66.webm` (15.9 s). I looked at the frames in `evidence/try-it/contact.png`. The recording dismisses the banner, so run the seed again before replaying.

## Other open items and new work

- Next ticket (resume): the `resume`, `row_finished` and `board_started` events and the row events `start`, `already_running`, `live`, `failed` and `timeout` are declared and not wired. The Resume button is the place to wire them.
- Suggested follow-up: one helper for "which tmux socket is this row on" (now in three places).
- Board messages: the first progress message was delivered. A later progress message and the final `foreman report` both warned "foreman and spool unavailable; event not saved", so the board does not have this report yet. The report is at this path.

## Round 2: merge of feat/done-mark (46b4bd6)

**Merge commit `37235ad`** (parents 80da9ae and 46b4bd6). It contains only the merge. The one conflict, in `lib/foreman/sessions.ex`, keeps both sides:
- The seen step's client listings are still read first (`SessionSeenObserver.listings/1`).
- Then my `list_tmux/1` runs: it reads the rows, makes one pane listing and one board window listing when board sessions exist, and runs the restart check.
- The registry returns its `external_available?` flag.
- The board windows are then taken from `list_tmux/1`. When that did not read them, they are `{:ok, []}` if there are no board sessions; if a board session has appeared since, the windows are read then.
- The `SessionSeenObserver.reconcile/3` step runs with their availability rule.

I did not feed done-mark's synthetic `{:ok, []}` (no board sessions) into the restart check, because the check would read it as "no server".

**Left uncommitted for you (tests only):**
- `test/foreman/tmux_restart_test.exs`:
  - The command-count test now counts the seen step's `list-clients` too. At the merge commit, that test (`:168`) fails because it still expects 1 command.
  - New test: a row ended by a restart is not marked seen or Done in that tick.
- `test/foreman_web/live/restart_banner_live_test.exs`: new test that the banner sits above the Pinned, Waiting and Done strips.

**Checks**
- **tmux commands per tick, external-only fixture** (one socket for panes; client listings for both sockets `default` and `foreman`): `tmux_restart_test.exs:168`.
  - Plain tick: 1 `list-panes`, 2 `list-clients`, plus first-screen `capture-pane` per pane (2 here).
  - Restart tick: 1 `list-panes` and 2 `list-clients`. That is the same listings as a plain tick, so the restart check still adds **0** commands. It captures nothing for the rows it ended.
  - With board sessions, add 1 `list-windows`, as before.
  - So the new totals are the base totals plus done-mark's 1 `list-clients` per socket.
- **Not seen or Done:** `tmux_restart_test.exs` "a row ended by a restart is not marked seen or Done in that tick". A client is focused on `%1` across two ticks; the second tick is a restart, and `seen_at` and `finished_at` stay nil. The real preview run agrees: all 5 restarted rows have null `seen_at`, `finished_at` and `finish_phase` (`evidence/r2-seen-done.log`). This holds because the seen step reads live rows after the restart check, and the restarted rows are removed from the registry's observed rows.
- **Banner position:** `restart_banner_live_test.exs` "the banner sits above the Pinned, Waiting and Done strips". The order is restart-banner, pinned-group, waiting-strip, done-strip, all-sessions.
- **Touched suites of both sides** (the list is in `evidence/r2-touched-files.txt`): `4 properties, 265 tests, 0 failures` (`evidence/r2-touched.log`).
- **Full suite:** `5 properties, 2416 tests, 27 failures` (`evidence/r2-full.log`). `comm -3 /private/tmp/main-health/a.txt evidence/r2-failures.txt` prints nothing.
- Compile with warnings as errors and `mix format`: clean.

**Preview**
- Migrated `foreman_restart_banner_preview`: done-mark's 3 migrations ran.
- Assets rebuilt with tailwind and esbuild.
- I stopped the old preview, PID 30736 (started 11:54:04), by PID.

**Try it (round 2)**
- URL: http://localhost:4827/sessions. Database `foreman_restart_banner_preview`; environment `/private/tmp/restart-banner/preview-env` with `FOREMAN_ROLE=all`.
- **Preview PID 28778**, started Fri Dec 4 12:28:51 2026. It runs from the final tree: merge commit plus the uncommitted test changes. Log: `evidence/r2-preview-server.log`.
- **Scratch tmux server PID 65559**, started Fri Dec 4 12:37:11 2026 (`tmux -L restart-banner-scratch`).
- **Real-detection seed:** `evidence/try-it-seed.sh`. It found 5 rows ended `restart`: 3 checked, the paid build not checked, and one with its reason (`evidence/r2-try-it-seed.log`). I ran it again afterwards so the banner is up now (`evidence/r2-try-it-seed-final.log`).
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/walkthrough.json`. Check passed (7 steps); record exited 0 with all 7 checks passing (`evidence/r2-try-it-record.log`).
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/evidence/try-it-r2/page@2805e0c38b12c71a4d853d2d589c4518.webm` (15.9 s). I looked at the frames in `evidence/try-it-r2/contact.png`.
- **Offered banner screenshots** (`verify ui --expect '#restart-banner'`, all clean, all looked at; contact sheet `evidence/r2-offered-contact.png`):

  | Size | Light | Dark |
  |---|---|---|
  | 1440x900 | 20261204-123719-ui | 20261204-123723-ui |
  | 820x1180 | 20261204-123726-ui | 20261204-123730-ui |
  | 390x844 | 20261204-123733-ui | 20261204-123737-ui |
