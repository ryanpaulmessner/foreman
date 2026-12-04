# fm-2a4.5 build report: snooze a session until a set time

Worktree `/Users/ryanmessner/dev/foreman-worktrees/session-snooze`, branch `feat/session-snooze`, base `34cc8a5a20434b24152d9e7283a473ebd675aac9`. All changes are uncommitted. I made no commits, pushes or merges and no ticket edits. I did not touch the live board, its database or Ryan's tmux servers. Evidence paths below are relative to `/Users/ryanmessner/dev/foreman/builds/fm-2a4.5/`.

## What changed

**Shared snooze, session subject**
- This reuses the card snooze table, the `Foreman.Snooze` machine, the three presets, the board tick wake and the menu choices. There is no new table and no migration, and the machine did not change.
- `Foreman.Snoozes.put("session", …)` accepts only a live session that is starting, working or idle and has no pending card. Otherwise it returns `{:error, :not_pending}` (`lib/foreman/snoozes.ex:273`).
- Session snoozes broadcast `sessions_changed`. Card snoozes still broadcast `requests_changed`.

**The rule to keep: a session that waits on Ryan is never hidden**
- `AgentSessions.step/3` wakes the session's snooze in the same transaction as the state write. It does so when the new state is a waiting state (`:asked`, `:permission_prompt`, `:usage_limit`). A dead state (ended or parked) closes the snooze (`lib/foreman/agent_sessions.ex:305-323`).
- The monitor's `observe_status/8` does the same when it changes a state (`:705`), and `card_opened/1` wakes it for any card (`:517`). The only write is to the `snoozes` row; the session row gets no second write.
- Backstops:
  - The tick wakes a snoozed session that already waits, and closes one whose session has ended (`snoozes.ex` `wake/4`).
  - The tree never hides a row whose label is Waiting on you (`session_tree.ex:57`).

**Labels and counts**
- `label_facts/2` carries `session_snoozed_until`. `SessionState.view/2` shows no Done mark while a session is snoozed (`session_state.ex:45`).
- The finish and seen times are kept, so a session that finished while it was snoozed is Done when it wakes.
- The Done strip, `Done <m>` and the folded build counts are all computed from the tree rows, so snoozed sessions are not counted.

**Sessions page, Tree and Grid**
- The Snooze action is an icon button with a tooltip and the accessible name "Snooze <name>". It sits in a fifth slot at the right end of the row, beside Mark as seen, Pin, Peek and Focus terminal.
  - It is a Fluxon dropdown with fixed positioning, so the panel does not clip it.
  - It shows on hover and focus, and always on touch screens.
  - It appears only on live Working, Done or Idle rows (`components/session_actions.ex:41`, `components/snooze_ui.ex:75`).
- Under the tree there is a folded `<details>` group "Snoozed <n>". Each row has the name (a link to the session), "until <clock>" with the full time on hover, and Wake. The group is not rendered when nothing is snoozed (`sessions_live.ex:1151`).
- A failed snooze shows "Not snoozed. Try again." in the board's result line (`sessions_live.ex:159`).

**Ryan's decision (card `2befce3a`, "Keep as parent")**
- A snoozed coordinator that still has builds on screen stays in the tree as their parent row, with no Done mark, and it also shows in Snoozed <n>.
- The existing `retain_parents` handles this, so the tree order does not change. Grid follows, because it is built from the same rows.

**Pinned:** a snoozed pinned session leaves the Pinned group while it is snoozed and comes back when it wakes. The pin is kept.

**CSS** (`assets/css/app.css`): rows now have five action slots.

| View and width | Slots | Width |
| --- | --- | --- |
| Tree, 601 px and up | 5 × 32 px | 176 px |
| Grid | 5 × 28 px | 148 px (before: 4 × 32 px, 140 px) |
| Tree, 600 px and below | Two rows of three: Peek and Focus on top, the hover actions below | 104 px |

An open menu raises its row's action area above the next rows' buttons.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| Snooze a Working, a Done and an Idle session: each leaves the tree and the Done count and shows in "Snoozed <n>" with its time | `test/foreman_web/live/session_snooze_live_test.exs:59` (Tree and Grid); `test/foreman/session_snooze_test.exs:32,41`; `test/foreman_web/session_tree_test.exs:91` |
| At the time (fake clock) or on Wake it is back with its real state; one that finished while snoozed is Done | `session_snooze_live_test.exs:90` (time, Tree and Grid) and `:59` (Wake, back as Done, Done count restored); `session_snooze_test.exs:69,79,155`; running preview, `evidence/wake/wake-demo.json` step "wake" (card-snooze back Done, Done 3→4) |
| A snoozed session that starts to wait on Ryan wakes at once, and its card notifies as today | Card: `session_snooze_test.exs:89` (the card stays in `pending_visible`, so Needs you and notifications behave as today). Permission prompt from the monitor: `:196`. Usage limit: `:103`. Each lifecycle event wakes inside the same transaction: `:124`. Page: `session_snooze_live_test.exs:112`. Running preview: `evidence/wake/wake-3-early.png`, back 31 ms after the event, snooze `woke|early` |
| A session that waits on Ryan has no session Snooze action | `session_snooze_live_test.exs:38` (Tree and Grid); refused by the board: `session_snooze_test.exs:48,55`; failed-snooze race: `session_snooze_live_test.exs:124` |
| A board restart keeps the snoozes and wakes the ones whose time passed | `session_snooze_test.exs:171` (real `Foreman.Runtime` start with an injected clock); a session that waits or ended while the board was down: `:183`; reload keeps it: `session_snooze_live_test.exs:162` |
| The group and the action work in Grid; a failed snooze shows "Not snoozed. Try again." | `session_snooze_live_test.exs:38,59,90,112,124,138` each run for Tree and Grid; `:171`; browser: `evidence/ui/results-after.json` (error text in all 12 cells) |
| `verify ui` of the Sessions page (snooze menu, Snoozed group) at 1440 and 820, light and dark | Screenshots below, also at 390 |
| Session that ends closes its snooze | `session_snooze_test.exs:141,148` |
| No second write to the session row in the status tick | `session_snooze_test.exs:229` (telemetry count of `UPDATE "agent_sessions"`, with and without a snooze) |

TDD note: I wrote the backend tests first. `evidence/logs/red-backend.log` shows 23 tests with 15 failures before the code, and `green-backend.log` shows them passing after. I wrote the LiveView tests after the UI code, so I have no red log for them.

## Browser evidence

**Preview setup:** port 4832, database `foreman_session_snooze_preview`, web role, `FOREMAN_CONFIG_DIR=/private/tmp/session-snooze/config`. Both tmux sockets were set to `session-snooze-scratch`, which was never started. Stub `claude` and `pi` were first on PATH.

**Base:** the "before" captures came from the base tree. I extracted it with `git archive` to `/private/tmp/session-snooze/base` and ran it on port 4833 against the same database, with no snoozes in the seed.

**Seed:** 12 sessions.
- Coordinators: main `foreman` and epics `sessions-attention` and `release-checks`, with their builds.
- States: Working, Done, Idle and Waiting on you.
- With `snoozed`, three sessions are snoozed at different times: release-docs (Working, 1 hour), card-snooze (Done, Tonight, or 2 hours when Tonight is less than 15 minutes away) and release-ui (Idle, Tomorrow).

**Tree, `verify ui`:** all 18 runs exited 0 with no console, page, network or LiveView errors.
- Each run used `--viewport` and `--local-storage phx:theme=<theme>`, and `computed_theme` matched in every run.
- Copies are in `evidence/verify/<before|after-none|after-folded>-tree-<size>-<theme>.png`. The run folders are listed in `evidence/verify/verify-*.txt`. Final after runs: `~/.cache/verify/runs/20261204-1507{14,17,19,21,24,26}-ui` (nothing snoozed) and `20261204-1507{43,46,48,51,53,56}-ui` (folded group). Before runs: `20261204-1449{21,24,27,30,32,35}-ui`.
- Only Tree is captured this way. `verify ui` takes one `--local-storage` key, and a second key replaced the first: my first after-folded set at 14:48 came out light for "dark". I found that from `computed_theme` and retook the set.

**Grid and the click-only states (Playwright, `evidence/logs/states.cjs`):** 3 widths × 2 themes × Tree/Grid.
- Before Grid: `evidence/ui-before/grid-<w>-<theme>.png`.
- Nothing snoozed: `evidence/ui-none/grid-<w>-<theme>.png`.
- Folded group, Grid: `evidence/ui/grid-<w>-<theme>-folded.png`.
- Snooze menu open: `evidence/ui/<tree|grid>-<w>-<theme>-menu.png`.
- Snoozed group open: `evidence/ui/<tree|grid>-<w>-<theme>-group-open.png`.
- Not snoozed. Try again.: `evidence/ui/<tree|grid>-<w>-<theme>-error.png`.
- `evidence/ui/results-after.json` records, in all 12 cells: row height unchanged on hover, the menu inside the viewport and on top of the next rows, 3 group rows, the exact error text, and no console or page errors.

**Wake and early wake:** `evidence/wake/wake-1-group-open.png`, `wake-2-by-hand.png` and `wake-3-early.png`, with `wake-demo.json`.

**What I looked at:** the contact sheets `evidence/ui/sheet-{menu,group-open,error,grid-folded}.jpg` and `evidence/verify/sheet-{before,after-none,after-folded,grid}.jpg`, plus full-size images of several cells.
- The first menu capture caught the open animation, so I added a wait and retook it.
- At 390 px the first five-slot version made names wrap more. I changed the tree to two rows of three slots and the grid to 28 px slots, then retook everything.

**`verify css-tokens`:** 53 tokens, 2 dynamic values skipped. Three findings remain, and none is a class: `bottom-end` is a Fluxon placement value, and the two `grid-` hits are DOM id prefixes. I removed the one real finding, the unused `bb-snoozed-group` class (`evidence/logs/css-tokens.txt`).

**Mockup:** I did not open the mockup. I used the spec's UI states table and the design pack's open findings: actions at the right end beside Focus terminal, and a snoozed session only in the group.

## Try it

- **URL:** http://localhost:4832/sessions
- **Preview server:** PID **81291**, the `beam.smp` for `mix phx.server`, started **Fri Dec 4 14:44:26 2026**. Its parent shell wrapper is PID 81284. Port 4832 is bound to 127.0.0.1. Log: `/private/tmp/session-snooze/preview.log`.
  - Its watcher children were started 14:44:27–29: mac_listener 81344, inet_gethost 81348, esbuild 81423 and tailwind 81511.
  - The tailwind watcher did not rebuild when I edited `app.css`. I rebuilt by hand with `mix tailwind foreman`, so the served CSS matches the source. After a CSS edit, run that again.
- **Database:** `foreman_session_snooze_preview`, migrated.
- **Environment:** `/private/tmp/session-snooze/preview-env`. It sets `FOREMAN_ROLE=web`, `PREVIEW=1`, `PORT=4832`, scratch config, stub launchers, and both tmux sockets to `session-snooze-scratch`.
- **No board tick:** with the web role, `Foreman.Runtime` does not run, so a snooze's time does not wake it in this preview. Wake and early wake work.
- **Seed** (from the worktree; it refuses any other database):
  ```sh
  source /private/tmp/session-snooze/preview-env && mix run /private/tmp/session-snooze/seed.exs          # nothing snoozed (walkthrough start)
  source /private/tmp/session-snooze/preview-env && mix run /private/tmp/session-snooze/seed.exs snoozed  # three snoozed
  ```
  It is now seeded with nothing snoozed.
- **Early wake by hand:**
  ```sh
  source /private/tmp/session-snooze/preview-env && mix run -e 'Foreman.AgentSessions.fire("22222222-2222-4222-8222-000000000011", :asked)'
  ```
  This fires `:asked` on release-docs after you snooze it.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.5/walkthrough.json`, 7 steps:
  1. Open Sessions.
  2. Snooze a Done session.
  3. Snooze a Working and an Idle session.
  4. Open the group.
  5. Wake.
  6. Snooze from the Grid.
  7. A session that waits on you has no Snooze.
- **Record result:** `walkthrough check` reported a valid file, and `walkthrough record --url http://localhost:4832` exited 0 with all 7 steps passing (`evidence/try-it/record-final.log`). I reseeded afterwards.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.5/evidence/try-it/page@dd0dd04c4fa244f29031d33886c9069f.webm` (14.8 s). I looked at its frames in `evidence/try-it/record-final-review.jpg`. The other `.webm` is an earlier passing recording.
- **Stop it:** `kill 81291`, by PID only. No scratch tmux server exists, so there is nothing to kill there.
- **Already stopped by PID:** the base server, beam 85452, started 14:45:18. Its wrapper 85445 and its watchers have exited, and port 4833 is free.

## Review (Standards, Spec, Risk, one after another; details in `evidence/review.md`)

**Standards**
- No Critical or Important findings. The binding state-machine rule holds: the work is on the `Foreman.Snooze` machine, with no status field.
- Fixed (Minor): the unused `bb-snoozed-group` class, and `snoozable?/2` is now private.
- Left (Minor): "Not woken. Try again." is error copy that the spec does not list. It shows only on an invalid id or a database error.

**Spec**
- Every acceptance line is met.
- Ryan's parent-row decision is applied.
- Where the spec is silent: the pinned group, the picker and the key rows behave as described above, and the session page shows no snooze. I named these rather than add copy.

**Risk**
- Fixed (Important): the 3 s tick took a session row lock for every open session snooze. Now it locks only snoozes that are due, or whose session waits or has ended (`snoozes.ex:121-139`). Card snoozes are unchanged.
- Safety fact: the early wake runs in the same transaction as the move to waiting, and it writes only `snoozes`. It is proven at level 4 by `session_snooze_test.exs:124,196,229`, and at level 5 in the running preview.
- No new locks:
  - `put` holds only the row lock.
  - The hooks reuse the name and row locks that the caller already holds.
  - Both orders of the card-versus-snooze race were walked through: the card's `fire` wakes a snooze that committed first, and `put` refuses a session whose card came first.
- No migration.

## Anything else open

- **fm-2a4.6 (finish notification)** is not built. Decision 6's "a snoozed session sends no finish notification; if it is Done when it wakes, it is sent then" falls to it. My label rule means a snoozed session is never Done, so a rule like "Done, and still Done 5 s later" already behaves correctly. fm-2a4.6 can read `label_facts(row).session_snoozed_until` or `Foreman.Snoozes.session_until/1`.
- **Name truncation:** at 820 px, tree names lose 36 px, and Grid card names at 1440 and 820 px are about 8 px narrower than before. Names already truncated there, and they keep their full-name tooltip. Possible follow-up to file: let the hover-only slots give way to the name at rest, the herdr pattern from the design pack.
- **Wake times in the preview:** with the web role the preview does not run the board tick, so a snooze's time cannot be watched there. The time path is covered by the tests that start the real Runtime.
- **Possible follow-up:** the dev tailwind watcher did not rebuild on `app.css` edits in this worktree. I saw this here and did not investigate further.

## Final gate

All commands ran in the worktree with `MIX_TEST_PARTITION=session-snooze`, `TMPDIR=/private/tmp/session-snooze/` and the Pi shims removed from PATH. OTP is 29, and there is no `.tool-versions`.

| Gate | Result |
| --- | --- |
| Base full suite (before any change) | 5 properties, 2488 tests, 27 failures (`evidence/logs/base-full.log`); all 27 are in main's known list `/private/tmp/main-health/a.txt` |
| Touched and neighbour suites (snooze, card snooze, session snooze, Sessions, Grid, pins, Done, seen, state, tree, status monitor, OS notifications, request commit, Needs you, keys, peek, picker, lifecycle, agent sessions, waiting-without-card, session page) | **392 tests, 0 failures** (`evidence/logs/touched-final.log`) |
| Final full suite | 5 properties, 2526 tests, 27 failures (`evidence/logs/final-full2.log`) |
| `comm -13` against the base failures and against main's list | **Empty** (`evidence/logs/new-failures.txt`) |
| `mix precommit` | Stops at the same hygiene finding as the base, `%{operator_path: 1}` (`evidence/logs/precommit.log`). None of my 12 changed or new files has a finding; `tickets/fm-4sj.md` at the base commit has 1 |
| The precommit steps after hygiene, run by hand | `compile --warnings-as-errors` passed, `format --check-formatted` passed, the Python script tests passed (24 tests), and the test step is the full suite above |
| `git diff --check` | Passed |
| `node --test test/scripts/browser_notifications_test.mjs` | 1 test passed |

An earlier full run (`evidence/logs/final-full.log`) had one extra failure, `LockedReplyTest` "reply keeps its prompt check inside the shared pane lock". It was a 5 s `Task.await` timeout while I was recording the walkthrough at the same time. The test does not use the snooze code. It passed 3 times out of 3 when run alone, and it passed in the final full run.
