# fm-2a4.4 build report

Implemented in `/Users/ryanmessner/dev/foreman-worktrees/done-mark`, branch `feat/done-mark`, against `1c07528ba433ada032ea944710d19e851ec84780`. All changes remain uncommitted. No tickets, live-board database, deployment, or live tmux panes were changed.

This report replaces the premature checkpoint. The coordinator corrected my context estimate, and I continued in this session.

## Changed

- Added nullable `finished_at` in its own reversible migration, without backfill.
- Added a nullable `finish_phase` column after Ryan approved decision `ead6b0ae-edc6-4870-b9d9-d74a4c927a3d`, answer `Add finish_phase`. The declared `SessionFinish` machine preserves resume suppression across monitor restarts. It distinguishes a launch with a task from a resume without adding a lifecycle state.
- The monitor records finish time in the state update. A focused terminal finish writes seen time in that same update. Client listings happen once per distinct socket before status observation, then the seen observer reuses them.
- `mark_seen/2` considers both state time and finish time. `mark_not_seen/1` restores an idle session's mark and uses its idle time when no finish exists.
- Added the shared Done badge and finished-time line. Label precedence is Waiting on you, In review, Done, Working, Idle. Tree order stays unchanged; Grid sorts Done after Waiting.
- Added the Done strip group, visible-label counts, and row actions beside Pin and Focus terminal in both views and the pinned group.
- Added folded build counts in both views. The declared `SessionDisclosure` machine opens folds for newly waiting builds and ignores a stale browser restore after that event.
- The session page uses the shared badge and shows Done instead of its previous Working summary fallback.

Generated documents are `docs/machines/session_finish.md` and `docs/machines/session_disclosure.md`.

## Acceptance evidence

Source paths below are relative to the worktree. Evidence paths are relative to this report's folder.

| Ticket acceptance | Evidence |
| --- | --- |
| Fake tmux: unseen finish within 10 seconds; focused finish is Idle; Done count | `test/foreman/session_finish_monitor_test.exs:7,125` records finish at six seconds and checks two successive focused turns. `test/foreman_web/live/session_done_live_test.exs:124` checks Done and its count in both views. Real timing evidence is below. |
| Terminal, output tab, and Mark as seen clear Done; Mark as not seen restores it | `test/foreman_web/live/session_done_live_test.exs:21,124`; `test/foreman/session_seen_store_test.exs:41,60`; `evidence/real-focus-clear.log`. The idle-without-finish case stores state_at. |
| First idle after resume is not Done; task launch is Done | `test/foreman/session_finish_monitor_test.exs:27,58,77`. Resume keeps its old finish but is seen, survives lost monitor history, and records the next turn. Launch and CLI dispatch also work when the first Working observation was missed. |
| Question waiting to idle without work keeps the old finish | `test/foreman/session_finish_monitor_test.exs:98`, including a session still in its launch phase. |
| In review wins and is excluded from Done | `test/foreman_web/session_state_test.exs:14`; `test/foreman_web/live/session_done_live_test.exs:55` exercises ticket report stage and both views. |
| Fold shows 1 waiting and 2 done; new waiting overrides a remembered fold | `test/foreman_web/live/session_done_live_test.exs:100`, for Tree and Grid. The test also sends a late restore after the waiting event. |
| Grid badge, strip, actions, and Done-after-Waiting order | `test/foreman_web/live/session_done_live_test.exs:55,124`; `evidence/focus-browser.log`; the Grid screenshot sets below. |
| Old rows have no Done after migration | `test/foreman/session_finish_migration_test.exs:10` migrates both columns up and down around an existing idle row. `test/foreman_web/live/session_done_live_test.exs:55` checks the old idle label. |
| Sessions Tree and Grid, plus session page, before and after at all requested sizes and themes | The screenshot matrix below. All verify runs were clean, and I inspected each image in the saved contact sheets. |

Failing-first logs include `finish-red.log`, `focus-red.log`, `seen-finish-red.log`, `resume-red.log`, `label-red.log`, `manual-red.log`, `ui-red.log`, `fold-red.log`, `detail-red.log`, `question-red.log`, and `dispatch-red.log`. Final passing runs are listed under Final gates.

## Real Claude and focused PTY

Used only `tmux -L done-mark-scratch`. Claude ran with scratch HOME and config directories, no user hooks, no tools, and the workspace trust prompt approved in the brief. The observer used the isolated test database with an explicit real tmux runner, not the test capture stub.

- An unseen real Claude turn became Done **4.411 seconds** after its final output line. `evidence/real-unseen-timing.log`.
- Attaching a PTY client and sending focus-in cleared Done on the **second monitor tick**. `evidence/real-focus-clear.log`, extracted from the first four lines of the retained full `real-focus.log`.
- A real turn while that pane was focused stayed Working until Idle. Its finish and seen timestamps were equal. No sampled tick showed Done. `evidence/real-focused-finish-r2.log` and `real-focused-probe.jsonl`.

The first probe accidentally used the test capture stub. A later probe exceeded the sandbox ownership timeout, and one scratch Claude turn hit a rotated OAuth token. These failed attempts remain in the evidence. The final probes use the real runner, an unlimited sandbox ownership period, and a refreshed scratch launch. No failed attempt is counted as acceptance evidence.

The scratch PTY clients were stopped by PID. The preview server, PID 55440, was stopped by PID. The monitor exited, the scratch pane processes were stopped by their listed PIDs, and only `done-mark-scratch` was killed. Port 4821 no longer responds. Temporary credential copies were removed.

## Screenshots

The preview used port 4821 and `foreman_done_mark_preview`, its own config directory, stub agent executables, and the scratch socket for both tmux labels. It contained 14 sessions, coordinators and builds, Done, Waiting, In review, Working, Idle, and a pinned Done build.

Each pattern below expands to all six cells: `1440x900`, `820x1180`, and `390x844`, each in `light` and `dark`.

| State | Screenshot folders under `evidence/screenshots/` |
| --- | --- |
| Before, Tree and session page | `before-tree-<size>-<theme>/` |
| Before, Grid | `before-grid-<size>-<theme>/` |
| After, Tree with both strip groups and shared session-page badge | `after-tree-<size>-<theme>/` |
| After, Grid with both strip groups and Done sorting | `after-grid-<size>-<theme>/` |
| Folded coordinator with 1 waiting and 2 done | `folded-tree-<size>-<theme>/`, `folded-grid-<size>-<theme>/` |
| No Done group | `no-done-tree-<size>-<theme>/`, `no-done-grid-<size>-<theme>/` |
| Keyboard-focused Mark as seen and Mark as not seen | `focus-tree-<size>-<theme>/`, `focus-grid-<size>-<theme>/`, files `seen.png` and `not-seen.png` |

The 48 `verify ui` runs produced 60 page screenshots, with no console, page, request, LiveView, or layout failures. They used `--viewport` and `--local-storage phx:theme=<theme>`. The tool's built-in matrix writes ReportSystem theme names, so the six cells were run separately with Foreman's actual theme key. Grid and remembered folds came from scratch browser storage. Each folder contains its result.json and summary.md.

The extra 24 focus screenshots came from Playwright. That probe checks accessible names, visible focus actions, and unchanged row height when focus moves. It passes in all twelve view, size, and theme combinations. `evidence/focus-browser.log` records the results.

I inspected every image through the saved `*-sheet.png` contact sheets. Done is green with a check-circle icon, distinct from blue Working, neutral Idle, and the high-contrast Waiting badge. Grid Done cards also have a green border. The first folded tablet capture hid the coordinator name behind its counts; I fixed that layout, retook the folded matrix, and inspected it again. The existing tall mobile navigation remains unchanged.

## Review

Standards, Spec, and Risk ran sequentially against the fixed base, without subagents. See `review.md`.

- Standards has no remaining Critical or Important finding. Stateful behavior uses declared machines; their documents are current.
- Spec review fixed resume suppression, missed-Working task launches, CLI dispatch launch eligibility, and question closure during launch. The UI review fixed folded tablet name clipping.
- Risk review retained executable checks for name-before-row lock order, stale pane and report rejection, command counts, unchanged-tick write suppression, and migration rollback. Real terminal behavior passed as described above.

`verify css-tokens` checked 46 tokens and skipped eight dynamic values. It reported three `grid-` strings, all DOM-id prefixes rather than CSS classes. The initial tool invocation could not find its expected Tailwind path; rerunning with this worktree's versioned Tailwind 4.1.12 binary completed the scan. No added class or variable was found missing. `evidence/css-tokens.log` retains the detector output.

## Final gates

Tests used `MIX_TEST_PARTITION=done-mark`, `TMPDIR=/private/tmp/done-mark/`, PATH without the Pi shims, and `--max-cases 4`. There is no `.tool-versions`; Elixir reports OTP 29. Test database creation and migration preceded the baseline.

| Gate | Result |
| --- | --- |
| Touched suites | **210 tests, 0 failures**. `evidence/touched-tests-final.log` |
| Stronger historical-finish resume check rerun | **6 tests, 0 failures**. `evidence/resume-history-final.log` |
| Full baseline | 5 properties, 2151 tests, 29 failures. `evidence/base-tests.log` |
| Final full suite | 5 properties, 2168 tests, 28 failures. `evidence/final-tests.log` |
| Failure comparison with `comm -13` | **No new failures**. `evidence/new-failures.txt` is empty. Full names are in `base-failures.txt` and `final-failures.txt`. |
| CoordinatorIntegrationTest, PaneEnvironmentTest, CLITransportTest, rerun separately | 2, 1, and 12 tests, all passing. `evidence/final-retry-*.log` |
| Python script suite | **24 tests pass**. `evidence/python-tests.log` |
| Compilation with warnings as errors, formatting, diff whitespace | Passed |
| `mix precommit --max-cases 4` | Stops at the existing hygiene finding `%{operator_path: 1}`. `evidence/final-precommit.log` |
| Hygiene compared with fixed-base git blobs | Same finding; `comm -3` output in `evidence/precommit-delta.txt` is empty. `evidence/base-hygiene.log` |

Precommit and the full suite are not green overall. Their remaining failures match the baseline. The gates after precommit's hygiene stop were run separately.

## Open and follow-up

No ticket acceptance item remains open. The board was already at `reported` from the earlier checkpoint, so a second report command was refused with next action `foreman review fm-2a4.4`. I did not retry or advance the coordinator's review stage; this replacement file is at the same report path.

No production deployment or half-day operator observation was attempted. Existing production deadlocks and baseline platform failures were not repaired by this ticket.

The coordinator should file this lesson proposal, since builders were told not to create tickets:

- check: relay or `foreman report` validation for a context-limit handoff in this build workflow.
- blocks: the earlier `foreman report fm-2a4.4 --path .../report.md` whose report claimed a context-limit handoff at 36% usage.
- passes: a completed report, or a partial context handoff with a measured usage near 85% or an explicit coordinator stop.
- build state: proposed, not implemented. The original brief already prohibited the early handoff; another prose reminder is not enough.

## Round 2

The coordinator committed round 1 as WIP `deb1411` and started a merge of origin/main. Evidence paths are relative to this report's folder.

### Part 1: merges

- **Merge 1, `f40f5f3`:** resolved the 7 conflicted files and kept both sides.
  - `agent_sessions.ex`: `observe_status/8` takes main's `pane` and `cleared` arguments plus this branch's `opts`.
  - `session_status_observer.ex`: calls it with main's rule-card absence list and this branch's `seen?:` decision.
  - `sessions_live.ex` and `session_grid.ex`: Peek and the seen action both appear in every row.
  - `app.css`: kept the peek panel CSS and this branch's narrow-layout rules.
  - `app.js`: `Panels`, `PeekOutput` and `PaneOutput` hooks.
  - `session_output_observer_test.exs`: main's capture counting plus the client listing.
- **Fixed a merge bug:** main's rule-card close fires `last_card_closed` inside the same transaction, before the finish step runs. That made a closed question look like Working→Idle and record a false finish. `observe_status` now reads the state before rule cards close. The regression test fails without the fix and passes with it: `test/foreman/session_status_monitor_test.exs:77`, logs `evidence/r2-rule-red.log` and `evidence/r2-merge-focused.log`.
- **Merge 2, `cbaf4dd`:** your note said origin/main moved to `9ebb867`. I fetched and merged it before the final tests and the preview. It had no conflicts, and none of its files overlap this branch.
- Ran `mix ecto.migrate` for the test database after each merge and for the preview database.

**Order in one monitor tick (unchanged except the fix above):**

1. Read tmux clients, once per distinct socket.
2. Read panes.
3. Capture the screen. The saved last screen is reused when main's capture rule allows it, at most one capture per pane.
4. Decide the status.
5. One locked transaction: project lock → close absent rule cards → open or refresh the rule card → lifecycle step → one row update writing state, `finished_at`, `finish_phase` and, if the pane is in front, `seen_at`.

**tmux command counts (tests green):**

| Case | Counts | Total | Main had |
| --- | --- | --- | --- |
| One board session per tick (`assert_tick_calls`) | 2 `list-clients`, 1 `list-panes`, 1 `capture-pane` | 4 | 2 |
| Working Pi or shell, 100 ticks | 200 `list-clients`, 100 `list-panes`, 5 `capture-pane` | 305 | 105 |
| Board sessions sharing one listing | 4 of them `list-clients` | 16 | 12 |
| 10 sessions over 100 ticks | 200 `list-clients`, 100 `list-panes`, 1,000 `capture-pane` | — | — |
| Output observer | 1 `list-clients`, 1 `list-panes`, plus captures | — | — |

- The extra `list-clients` calls come from the seen ticket (fm-2a4.3, one read per distinct socket per tick; the test config has 2 sockets). Main does not have that ticket yet. Done adds no tmux command, and capture counts equal main's.
- In the 10-session case the saved capture is read from the database once per session and written 50 times.

### Part 2: review fixes (uncommitted)

**(a) Row action slots.**
- Every row now has four fixed 32 px slots, spaced 36 px apart, in this order:
  1. Mark as seen / Mark as not seen
  2. Pin
  3. Peek
  4. Focus terminal
- A slot whose button is hidden at rest still takes its space. The order is the same in the tree, the pinned group and the grid. Mark as seen now uses a check icon, so it does not look the same as Peek's eye.
- Browser check `/private/tmp/done-mark/action-slots.cjs`, run at 3 widths × 2 themes × Tree/Grid:
  - Tree: Focus terminal is at one x on all 15 rows, pinned row included: 1367 at 1440 px, 757 at 820, 327 at 390.
  - Grid: every card has its slots at offsets 0, 36, 72 and 108 px, and no action is outside its card. All grid card headers are 32 px high at all widths.
  - Logs: `evidence/r2-slots-final.log`, `evidence/r2-grid-head.log`. The first failing run is in `evidence/r2-slots-red.log`.
- Layout changes this needed:
  - The tree action column is 140 px (was 104).
  - Below 600 px the Grid is one column. At 390 px, two-column cards were 142 px wide inside, too narrow for four slots.
  - Long names in grid card headers now truncate (full name on hover and on the card's second line) instead of pushing the actions to a second line.

**(b) Done strip.**
- Done strip cards have the Done green left accent, `var(--success)`, the same color as the Done badge. Waiting cards keep the dark accent in light theme and the white one in dark theme.
- Computed colors in both themes: Done `oklch(0.627 0.194 149.214)`, Waiting `oklch(0.274 0.006 286.033)` (light) and `oklch(1 0 0)` (dark). Log: `evidence/r2-colors-final.log`; failing first: `evidence/r2-colors-red.log`.
- Each Done strip card has a Peek button (`#done-peek-<id>`). The card is a link layer plus the button, like the Waiting cards.
- Test: `test/foreman_web/live/peek_live_test.exs` "a Done strip card offers Peek without leaving Sessions". It failed without the button: `evidence/r2-strip-red.log`.

**(c) A peek counts as seeing.**
- `PeekLive` now uses the same dwell machine as the output tab, `ForemanWeb.SessionSeen`, which is the declared `SessionSeenDwell`. Two seconds with the peek shown, the tab visible and the window focused marks the session seen.
- The `PeekOutput` hook now sends focus as well as visibility, and also on window focus and blur.
- Tests in `test/foreman_web/live/peek_live_test.exs`:
  - "only two seconds in a focused visible peek clears Done": visible but unfocused, or focused but hidden, writes nothing in 2.1 s. Visible and focused writes `seen_at` after at least 2,000 ms.
  - "blurring or closing a peek before its dwell leaves Done unread".
  - With the dwell call disabled, both tests failed: `evidence/r2-peek-red.log`.

Also added `id="done-count"` to the strip count for the walkthrough checks.

### Final gates (final tree: HEAD `cbaf4dd` plus the uncommitted round-2 fixes)

| Gate | Result |
| --- | --- |
| Touched and neighbour suites (finish, seen, status monitor, output observer, captures, message queue, resume, panels, card ask/queue, state/tree/grid, peek, Done, seen, pins, Sessions, session page, output, Needs you, card questions) | **346 tests, 0 failures** (`evidence/r2-final-touched.log`) |
| Full suite | 5 properties, 2342 tests, 27 failures (`evidence/r2-final-full.log`) |
| `comm -13` against main's known list `/private/tmp/main-health/a.txt` | **No new failures** (`evidence/r2-final-new-failures.txt` is empty). The known flake "a quiet pane goes working -> idle" did not fail. |
| `mix precommit` | Stops at the same baseline hygiene finding, `%{operator_path: 1}` (`evidence/r2-final-precommit.log`). |
| Compile with warnings as errors, formatting, `git diff --check` | Pass |
| `verify css-tokens` against `f40f5f3` | 22 tokens checked, 1 dynamic skipped. The only finding is the `grid-` DOM-id prefix, not a class. |

### Screenshots (final tree)

- 24 `verify ui` runs, all clean, 30 screenshots. Each folder is `evidence/screenshots/r2b-<after|folded>-<tree|grid>-<1440x900|820x1180|390x844>-<light|dark>/`.
- The `after-tree` runs also include the Done session page.
- I looked at every contact sheet: `r2b-after-tree-sheet.png`, `r2b-after-grid-sheet.png`, `r2b-after-detail-sheet.png`, `r2b-folded-tree-sheet.png`, `r2b-folded-grid-sheet.png`.
- The folded runs wait for the build counts element. Without that wait, `verify` took the screenshot before the remembered fold was applied.
- The `r2-*` folders are an earlier round-2 set, before the grid-header and one-column fixes. They are superseded; I left them because the guard refused deletion.
- Minor and left open: at 820 px the pinned tree row truncates its name to "done-m…" because the action column is now wider. The full name is in the hover title.

### Commits

- Committed by me: `f40f5f3` (merge 1) and `cbaf4dd` (merge 2) only.
- **Uncommitted:** the round-2 fixes in `assets/css/app.css`, `assets/js/panels.js`, `lib/foreman_web/components/session_actions.ex`, `lib/foreman_web/live/peek_live.ex`, `lib/foreman_web/live/sessions_live.ex`, `lib/foreman_web/session_grid.ex`, `lib/foreman_web/session_seen.ex` and `test/foreman_web/live/peek_live_test.exs`.
- Not pushed.

## Try it

- **URL:** http://localhost:4821/sessions
- **Preview server:** PID **72985** (`mix phx.server`; PID file `/private/tmp/done-mark/preview-try-it.pid`, log `/private/tmp/done-mark/preview-try-it.log`).
  - `PORT=4821`, database `foreman_done_mark_preview` (migrated), `FOREMAN_CONFIG_DIR=/private/tmp/done-mark/config`.
  - Both tmux sockets are the scratch server `done-mark-scratch`, which has PID **50463**. `FOREMAN_SESSION=try-it-fm-2a4.4`, role `web` (no monitor, so the seeded states stay put).
  - Started on the final tree: HEAD `cbaf4dd` plus the uncommitted fixes.
- **Seed:** 14 sessions.
  - Done: coordinator `foreman` and builds `release-docs`, `release-tests`, `done-mark`.
  - Waiting on you: `needs-answer`, `release-build`.
  - In review: `review-output`.
  - Working and Idle: the rest.
  - `done-mark` is pinned and Done.
  - `release-checks` has a waiting build and two done builds. To see it folded, click its chevron; the fold shows "1 waiting · 2 done".
  - Reseed with `source /private/tmp/done-mark/preview-env && mix run /private/tmp/done-mark/seed.exs && mix run /private/tmp/done-mark/review-seed.exs` from the worktree.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/walkthrough.json`, 6 steps:
  1. Open Sessions; the Done strip shows 4.
  2. A Done row in the tree.
  3. Mark as seen: the row is Idle and the count is 3.
  4. Mark as not seen: Done again and the count is 4.
  5. Switch to Grid.
  6. Open the Done session page.
- **Record result:** `walkthrough check` reports a valid file. `walkthrough record --url http://localhost:4821 --out .../evidence/try-it` exited 0 with all 6 steps passing, on the final tree.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/evidence/try-it/page@063f22c5da2dd926fb18035cee8e02e0.webm`. The two other `.webm` files in that folder are earlier passing recordings, from before the last CSS change and before the second merge. I watched frames from an earlier recording; the steps match the description.
- **Stop it:** `kill 72985`, then `tmux -L done-mark-scratch kill-server`. Stop only by PID or by that socket name; never use a pattern kill.

## Round 3

The coordinator committed round 2 as `9ce4003` and started a merge of `c2a6d03`: keyboard keys plus the status-line evidence. Evidence paths are relative to this report's folder.

### Merge `adc3964` (the only commit I made this round)

I resolved the 4 conflicted files and kept both sides:

- `lib/foreman/agent_sessions.ex`: `label_facts/1` returns this branch's `finished_at` and `seen_at` plus main's `status_rule`, `last_seen_at` and `output_at`.
- `lib/foreman_web/session_state.ex`: this branch's `unseen_finish?/1` plus main's `evidence_line/3` and its helpers.
- `test/foreman_web/live/peek_live_test.exs`: the two peek-dwell tests and their helpers, plus main's two peek-header evidence tests.
- `test/foreman_web/session_state_test.exs`: the Done label test plus main's three evidence tests.

The merge commit holds only this resolution. It compiles with warnings as errors and is formatted. Both fixes below are uncommitted.

### Done and the evidence part (uncommitted fix)

**Decision:** a Done row keeps "finished <time> ago" and gets no evidence suffix. The specs agree:

- `docs/specs/session-status.md` has no Done row in its UI states table. Its out-of-scope list sends "done, not yet seen" to spec 4, Sessions page polish.
- `docs/specs/sessions-polish.md` decision 3 and its UI table give the Done line as "Done" · "finished <time> ago".
- `docs/specs/sessions-attention.md` does not exist.

**One exception, from `session-status.md`:** its "pane could not be read" row covers any last status. So a live Done row whose pane cannot be read keeps the Done label, and its second line becomes "Status from <time>. The board cannot read this pane now."

**Code:** `ForemanWeb.SessionState.evidence_line/3` has a `Done` clause after the unreadable clause. Without the fix, a Done row showed "for 5 min · screen", replacing the finish line.

**Tests** in `test/foreman_web/session_state_test.exs`:
- One per signal: `screen`, `rule`, `title`, `report`, `activity` and none. Each keeps "finished 5 min ago" and turns Idle once seen.
- An unreadable Done pane: keeps the Done label with the unreadable line.
- Red: `evidence/r3-done-evidence-red.log` (5 failures). Green: `evidence/r3-done-evidence-green.log` (33 tests).

### Keys with the Done strip (uncommitted fix)

- Done strip cards had no `data-key-row`, so j and k skipped them while the Waiting cards above were included. Each Done strip card now has `data-key-row="/sessions/<id>"` and `data-key-peek="<id>"`, like the Waiting cards.
- Test: `test/foreman_web/live/keys_live_test.exs`, "Done strip cards are key rows with a peek target, in drawn order". Red: `evidence/r3-done-keys-red.log`. Green: `evidence/r3-done-keys-green.log` (8 tests).

### Browser checks on the preview (`/private/tmp/done-mark/keys-probe.cjs`, log `evidence/r3-keys-probe.log`)

**j and k:** in Tree and Grid at 1440 and 390 px, j visited all 21 rows in drawn order, and the rows run top to bottom. The order is:

1. pinned
2. Waiting 2
3. Done 4
4. the 14 tree rows or grid cards

j stops at the last row, and k walks back in reverse. The four action slots are buttons inside a row, not rows, so they add no stops. Open and peek do nothing while focus is on one of those buttons, which is main's existing rule.

**Space and the peek dwell:** with j and k on the release-tests Done strip card, Space opened the peek.

| Time after Space | Done count | Peek badge |
| --- | --- | --- |
| 1.2 s | 4 | Done |
| 2,075 ms | 3 | Idle |

The page was visible and focused throughout.

**Action slots:** rechecked after the merge (`evidence/r3-slots.log`). Focus terminal is at one x on all 15 tree rows, pinned included: 1367, 757 and 327 at the three widths, in both themes. Every grid card keeps its slots at offsets 0, 36, 72 and 108 px, and every card header is one line. The Done strip still uses `var(--success)` in both themes (`evidence/r3-colors.log`).

### Gates (final tree: `adc3964` plus the uncommitted fixes)

| Gate | Result |
| --- | --- |
| Touched and neighbour suites: finish, seen, status monitor and status, output observer, captures, message queue, resume, panels, keys, state/tree/grid, Keys LiveView, peek, Done, seen, pins, Sessions, session page, output, Needs you | **402 tests, 0 failures** (`evidence/r3-touched.log`) |
| Status rules, status migration and long prompt | 32 tests, 0 failures |
| Full suite | 5 properties, 2384 tests, 27 failures (`evidence/r3-full.log`) |
| `comm -13` against `/private/tmp/main-health/a.txt` | **No new failures** (`evidence/r3-new-failures.txt` is empty). The known flake did not fail. |
| `mix precommit` | Stops at the same baseline hygiene finding, `%{operator_path: 1}` (`evidence/r3-precommit.log`). |
| Compile with warnings as errors, formatting, `git diff --check` | Pass |

### Screenshots (final tree)

- 12 clean `verify ui` runs: Tree and Grid at 1440x900, 820x1180 and 390x844, in light and dark. Folders: `evidence/screenshots/r3-after-<tree|grid>-<size>-<theme>/`.
- I looked at both contact sheets, `r3-after-tree-sheet.png` and `r3-after-grid-sheet.png`:
  - Done rows and cards show "finished 2 min ago" with no suffix.
  - Working and Idle show their evidence part, for example "activity rule".
  - The Idle badge has its neutral fill.
  - The green Done badge and Done strip still stand out.

### Uncommitted (for the coordinator)

`lib/foreman_web/live/sessions_live.ex` (Done strip key rows), `lib/foreman_web/session_state.ex` (Done clause), `test/foreman_web/live/keys_live_test.exs`, `test/foreman_web/session_state_test.exs`. Nothing is pushed.

### Try it (round 3)

- **URL:** http://localhost:4821/sessions
- **Preview:** PID **20258**, started **2026-12-04 11:35:30 EST**, on the final tree.
  - Migrated, then seeded fresh with the 14 sessions, and reseeded after the keys probe marked release-tests seen.
  - `PORT=4821`, database `foreman_done_mark_preview`, `FOREMAN_SESSION=try-it-fm-2a4.4`.
  - Both tmux sockets are `done-mark-scratch`, PID 50463.
  - PID file `/private/tmp/done-mark/preview-r3.pid`, log `/private/tmp/done-mark/preview-r3.log`.
  - Round 2's preview, PID 72985, was stopped by PID.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/walkthrough.json`. `check` reports a valid file, and `record` exited 0 with all 6 steps passing (`evidence/try-it/record-r3.log`).
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/evidence/try-it/page@84359cb5fbfd9bb67d6f3cde23db0e26.webm`. I did not watch frames of this one.
- **Stop it:** `kill 20258`, then `tmux -L done-mark-scratch kill-server`.
