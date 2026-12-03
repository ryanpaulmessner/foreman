# fm-2a4.1 build report

Latest result: [Round 2](#round-2) fixes both coordinator polish findings. Its screenshots supersede the first round's after images.

Implemented in `feat/pins`, without commits. Review base is `a4fc36103a0aa81238db73711cf15b7d90c53399`.

## Changed

- Added nullable `agent_sessions.pinned_at` in its own reversible migration. No default or backfill.
- Added `AgentSessions.pin/2`, `unpin/1`, and `pinned/1`. Pin is idempotent. Pins sort oldest first. `now:` supplies the test clock.
- Added the declared `SessionPin` machine and generated `docs/machines/session_pin.md`.
- Pins expire exactly seven days after `ended_at`. Reads prune expired pins. A resume after the deadline also clears the old pin, even if no page read ran during the gap.
- Added the Pinned group above the waiting strip in Tree and Grid. Pinned grid cards are compact and do not start duplicate terminal readers. The existing main lists and their order stay unchanged.
- Added shared Pin/Unpin controls beside Focus terminal. They have accessible names and native title tooltips. Hover and keyboard focus reveal them without a layout change. Non-hover devices show the button directly. The later touch menu remains deferred, as the brief directs.

## Acceptance evidence

Paths in this table are relative to this worktree unless they start with `evidence/`, which means this report's sibling folder.

| Acceptance | Evidence |
| --- | --- |
| Pin appears in Pinned and tree, survives reload, Unpin removes it | `test/foreman_web/live/session_pins_live_test.exs:40`; board persistence at `test/foreman/session_pins_test.exs:65` |
| Board restart preserves pins | `evidence/restart-before.txt:1` and `evidence/restart-after.txt:1` have the same three names, excluding psql timing. Stopped scratch server PID 9253 and restarted it as 88823. The restarted HTTP page rendered Pinned 3. |
| Two pins retain pin order | `test/foreman/session_pins_test.exs:6`, including repeated Pin without reordering |
| No pins means no group | `test/foreman_web/live/session_pins_live_test.exs:16` and `:43`; screenshots in `evidence/screenshots.md:1` |
| Ended session remains pinned, then expires at seven days | `test/foreman/session_pins_test.exs:16`, with checks one second before and at the boundary; resume gap at `:26`; ended visibility in both views at `test/foreman_web/live/session_pins_live_test.exs:26` |
| Grid, keyboard, accessible name, tooltip | `test/foreman_web/live/session_pins_live_test.exs:12`; browser checks in `evidence/check-browser.mjs:1` and `evidence/browser-behavior.json:1` |
| Height stays fixed on hover | `evidence/browser-behavior.json:1`: Tree 43/43 px at 1440, 47/47 px at 820; Grid 223/223 px at both widths. Opacity is 0 at rest and 1 on hover and focus. Enter unpins and pins. |
| Reversible migration, no backfill | `priv/repo/migrations/20261203181407_add_pinned_at_to_agent_sessions.exs:4`; `evidence/migration-roundtrip.log:1` runs down and up on the isolated test database. Down leaves zero matching columns. Up reports `pinned_at|YES|`, nullable with no default. |
| Before/after Tree and Grid, pins/no pins, both widths and themes | All 1440x900 and 820x1180 captures are indexed with full paths in `evidence/screenshots.md:1`. This includes no pins, two pins, keyboard focus, and an ended pin. |

## UI checks

All 44 indexed screenshots were inspected through the saved contact sheets. The 1440 and 820 layouts have no clipping or overlap. Pin controls sit beside Focus terminal, not below the badge. Both themes use the existing badge and panel styles. Every indexed verify run reports clean, with connected LiveView and no console, page, request, or layout errors.

- `evidence/before-corrected-ui.log` has eight baseline captures.
- `evidence/two-pins-final-ui.log` has sixteen captures, with and without keyboard focus.
- `evidence/ended-pins-ui.log` has eight captures.
- `evidence/no-pins-final-ui.log` has twelve captures, including supplemental 390x844 checks.
- Contact sheets are the matching `*-sheet-*.jpg` files in `evidence/`.

The first capture loop supplied two `--local-storage` flags. Verify accepts only one, so those initial dark captures were light. They are superseded. `evidence/verify-setup.mjs` sets the view and optional focus as browser setup. Verify itself receives `--local-storage phx:theme=<light|dark>` and runs unchanged. The index records the actual `data-theme` value. For corrected baseline shots, I temporarily removed only this session's implementation diff, captured the original page, then restored the diff.

Also ran `verify ui --matrix`, recorded in `evidence/mobile-matrix.log`. That tool applies ReportSystem theme names, so the explicit `phx:theme` captures are the theme evidence. The phone grid remains dense, as in the existing page.

Direct mockup inspection was unavailable: the artifact URL returned a browser challenge with HTTP 403. I used the approved design pack's UI states and explicit row-action placement correction. This is the one visual comparison not performed.

## Tests and final gate

Environment: OTP 29. There is no `.tool-versions` in this checkout. Tests used `MIX_TEST_PARTITION=pins`, `TMPDIR=/private/tmp/pins/`, and PATH without the Pi shims. Preview-only socket overrides were not used for the final test runs.

Fresh results:

- Touched context, lifecycle, Tree and Grid suites: **74 tests, 0 failures**, `evidence/touched-tests.log`.
- Full suite: **5 properties, 1841 tests, 28 failures**, `evidence/final-tests.log`.
- Base suite before code changes: **5 properties, 1832 tests, 28 failures**, `evidence/base-tests.log`.
- Both full runs include the permitted `PaneEnvironmentTest` flake. Isolated CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest reruns pass: **13 tests, 0 failures**, in `evidence/base-rerun.log` and `evidence/final-rerun.log`.
- After removing that verified flake from both failure lists, both have **27 identical failures**. `comm -3` output is empty in `evidence/failure-diff.txt`.
- `mix precommit --max-cases 4` stops on the same baseline hygiene failure, `%{operator_path: 1}`, in unchanged `tickets/fm-4sj.md`. Both runs are saved. `comm -3` output is empty in `evidence/precommit-diff.txt`.
- Ran the tasks after that blocked alias separately: warnings-as-errors compilation passes, formatting passes, and Python tests pass, **24 tests**. `git diff --check` passes.
- `verify css-tokens` checked 40 tokens and skipped 2 dynamic values. Its one finding is a false positive: `grid-` at `lib/foreman_web/session_grid.ex:39` is a DOM-ID prefix, not a class. There are no missing new CSS classes or theme variables. See `evidence/css-tokens.log`.

Touched-suite command:

```sh
mix test --max-cases 4 \
  test/foreman/session_pins_test.exs \
  test/foreman/agent_sessions_test.exs \
  test/foreman/session_lifecycle_context_test.exs \
  test/foreman_web/live/session_pins_live_test.exs \
  test/foreman_web/live/sessions_live_test.exs \
  test/foreman_web/live/sessions_grid_live_test.exs \
  test/foreman_web/session_grid_test.exs \
  test/foreman_web/session_tree_test.exs
```

Failing-first evidence is saved as `pins-red.log`, `order-red.log`, `expiry-red.log`, `live-red.log`, `grid-red.log`, and `resume-red.log`, with corresponding green logs or the final touched-suite run. The ended-view and safety cases were added as regression coverage after the primary slices.

## Sequential self-review

Ran Standards, then Spec, then Risk myself. No subagents.

### Standards

Fixed an Important finding: expiry's ignored-event condition belonged in the declared machine, not in `change_pin/3`. `SessionPin` now guards expiry and Pin with the supplied clock fact. Also documented that `pinned/1` prunes stored pins. Regenerated the machine document. Final pass has no Critical or Important findings. Details: `evidence/review-standards.md`.

### Spec

The first rendered pass exposed overlap between the floated view switch and the Pinned heading at 820. Added `clear: both` to the group and repeated the captures. Final pass has no Critical or Important code findings. Direct mockup comparison remains unavailable as noted above. Details: `evidence/review-spec.md`.

The existing page resets streams on refresh, which can drop keyboard focus after an action. The button is keyboard reachable and Enter works, but this ticket does not redesign that existing refresh behavior. Existing retained ended parents and ended sessions with open cards also keep their existing tree behavior.

### Risk

The migration adds only one nullable column. Pin writes take the existing name and row locks and update only `pinned_at`. The identity changeset does not accept that field. Context tests prove that stale caller structs cannot make pin writes overwrite lifecycle facts, and lifecycle writes preserve unexpired pins. Down/up execution proves rollback. Final pass has no Critical or Important findings. Details: `evidence/review-risk.md`.

Deploy the migration before starting the new code. Do not roll back the column while new code is running.

## Cleanup and open items

The preview used only `foreman_pins_preview`, scratch configuration, stub executables, port 4813, and `pins-scratch`. Stopped preview PIDs 9253 and 88823, browser daemon PID 66005, and scratch tmux PID 7330 by PID. Port 4813 no longer answers. Scratch databases remain for inspection.

No commits, pushes, merges, ticket changes, live-board restart, or live database writes. The report and evidence are ready for coordinator review. No new ticket was created. Possible follow-up work is the existing stream-reset keyboard focus behavior and the verification tool's DOM-prefix false positive.

## Round 2

Both Important polish findings are fixed. No commits or ticket changes.

### Row layout and persistent marks

Pinned Tree rows now use the same `.bb-session-row` columns as the main tree. Removed their separate three-column layout. They show the name and kind tag, ticket and branch, agent and model, badge, and actions. Build names also show `from <coordinator>` without tree indentation. The agent column follows the main tree's existing responsive rule and is hidden at 820.

Pinned buttons use a filled bookmark and an always-visible `.bb-session-pin-pinned` class in every location. Unpinned buttons retain the outline icon, hidden at rest and visible on hover or keyboard focus. The icon occupies the same space in both states.

Regression tests were written first in `test/foreman_web/live/session_pins_live_test.exs:12` and `:34`. Both failed on the old markup, then passed after the changes. `evidence/r2-red.log` records the two assertion failures. `evidence/r2-green.log` records all five pin LiveView tests passing.

### Browser checks and screenshots

Retook and inspected all 16 requested images: Tree and Grid, two pins and an ended pin, 1440x900 and 820x1180, light and dark. The two-pin fixture includes a coordinator and its build so the provenance text is visible. Every verify run is clean, with connected LiveView and no browser or layout errors.

Full screenshot paths are in `evidence/r2-screenshots.md`. The inspected contact sheets are:

- `evidence/r2-two-pins-ui-sheet-0.jpg` and `-1.jpg`.
- `evidence/r2-ended-pins-ui-sheet-0.jpg` and `-1.jpg`.

I also opened the 1440 and 820 light Tree images individually to check the column boundaries. Filled marks are visible without hover in both groups and on the grid cards, including the ended pin.

`evidence/r2-browser.mjs` asserts alignment, resting mark visibility, filled icons, outline focus visibility, and unchanged hover heights. It passed in all eight combinations of width, theme, and view. Its measured output is `evidence/r2-browser.json`.

| Width | Column | Pinned x | Tree x |
| --- | --- | --- | --- |
| 1440 | Ticket | 590.890625 | 590.890625 |
| 1440 | Agent | 873.6875 | 873.6875 |
| 1440 | Badge | 1048.1875 | 1048.1875 |
| 1440 | Actions | 1331 | 1331 |
| 820 | Ticket | 271 | 271 |
| 820 | Badge | 496 | 496 |
| 820 | Actions | 721 | 721 |

These positions match in both themes. Live pinned Tree rows also have the same height as their corresponding main-tree rows. Every checked row and card keeps its height on hover. The ended row has more content, but its height also stays fixed on hover.

### Final round 2 gate

- Touched suites: **76 tests, 0 failures**, `evidence/r2-touched-tests.log`.
- Full suite: **5 properties, 1843 tests, 28 failures**, `evidence/r2-full-tests.log`.
- All 28 failure names match the original baseline exactly. The raw `comm -3` result is empty in `evidence/r2-raw-failure-diff.txt`.
- The combined flake rerun hit PaneEnvironmentTest again. Running that file alone then passed, **1 test, 0 failures**, `evidence/r2-pane-alone.log`. The other 12 tests passed in the combined rerun. Excluding that known flake from both sides also gives an empty comparison, `evidence/r2-failure-diff.txt`.
- `mix precommit --max-cases 4` stops at the unchanged baseline hygiene failure, `%{operator_path: 1}`. Compilation with warnings as errors, formatting, and `git diff --check` pass separately.
- CSS-token check covered 57 tokens and skipped 3 dynamic values. Its only finding remains the non-CSS `grid-` DOM prefix. No new missing style was found.

Reviewed the round 2 changes sequentially. Standards: the new mark derives from persisted pin data and adds no state machine or new state. Spec: both requested display corrections are present, with regression and browser evidence. Risk: no persistence or lifecycle changes in this round. No Critical or Important findings remain from these checks.

Stopped preview PID 22038 and scratch tmux PID 21250 by PID. Port 4813 no longer answers.

### Correction check for the coordinator

The first round used a compact Pinned layout and treated Pin only as a hover action. That made the page pass functional tests while hiding the saved preference and breaking column alignment. Searches found no existing lesson or hook for this specific case.

The new LiveView tests catch missing identity columns, provenance, and persistent-mark markup. The browser script catches the rendered alignment and visibility mistakes. Proposed lesson ticket, not created because build sessions must not create tickets:

```text
check: browser regression, evidence/r2-browser.mjs
blocks: a separate three-column .bb-pinned-row layout; opacity 0 for a pinned mark at rest
passes: shared tree columns; filled pinned marks at rest; outline unpinned marks on focus
build state: built and passed in this ticket's evidence; coordinator can promote it to the repo's UI checks
```

## Try it

Preview is **running** at committed HEAD `0897fc9f379dfcc0d17aa1f035dce2851d234752`, with a clean worktree. No commit was made by this session.

- Preview PID: **86280**, also saved in `evidence/try-it-server.pid`.
- URL: **http://localhost:4813/sessions**.
- Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-2a4.1/walkthrough.json`.
- Video: `/Users/ryanmessner/dev/foreman/builds/fm-2a4.1/evidence/try-it/page@d1d0f6186daab79e731856c77a1aa4c0.webm`.
- Server log: `evidence/try-it-server.log`.

The process environment was checked. It has `FOREMAN_SESSION=try-it-fm-2a4.1`, `PORT=4813`, database `foreman_pins_preview`, config directory `/private/tmp/pins/config`, and `pins-scratch` as both tmux sockets. Stub `claude` and `pi` executables are first on PATH. The server uses the existing isolated preview script, with runtime workers disabled. The scratch tmux server remains running too.

Start command, run from this worktree:

```sh
source /private/tmp/pins/env
export PATH=/private/tmp/pins/bin:$PATH
export FOREMAN_SESSION=try-it-fm-2a4.1 MIX_ENV=dev
nohup mix run --no-start /private/tmp/pins/preview.exs > /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/evidence/try-it-server.log 2>&1 &
```

The preview reuses the earlier fixture: one main coordinator, three epic coordinators, and nine builds, including one ended build. The startup script seeds that shape when the scratch database is empty. The walkthrough selectors refer to the existing fixture IDs. Starting-state seed/reset command:

```sh
psql -X postgresql://postgres:postgres@localhost/foreman_pins_preview \
  -c 'UPDATE agent_sessions SET pinned_at = NULL'
```

Validation and recording commands:

```sh
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs check \
  /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/walkthrough.json
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/walkthrough.json \
  --url http://localhost:4813 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/evidence/try-it
```

`check` passed with six steps. The final `record` command exited 0 and produced the 13.24-second video above. It opens Sessions, pins navigation and navigation-1, checks their order and filled marks, reloads and checks persistence, switches to Grid, then unpins the build while keeping it in the main grid. I inspected extracted video frames in `evidence/try-it/contact-sheet.png`.

The first recording attempt failed because the narration panel covered the pin control. The walkthrough now moves and collapses that panel in its first step so it cannot block the app. The retained failed video is `page@d7e9a1ee17e181899fccdf4ef8c53e17.webm`; use only the successful video linked above.

After recording, ran the reset command again. `evidence/try-it-reset.log` confirms **13 sessions, 12 live, 1 ended, 0 pinned**. A fresh HTTP request returned 200 and showed no Pinned group. The preview is left running with no pins for Ryan to try by hand.

