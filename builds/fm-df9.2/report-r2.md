# fm-df9.2 round 2

The merge and polish are complete. The isolated preview is running for Ryan at **http://localhost:4818**.

This builder committed only the authorized merge, `bbbba3862500a2e4d8d520ab3bf9bd57adbb5e2c`. The coordinator subsequently committed the polish and merged main. The preview now runs the clean HEAD `48459de1f6004193d8fb24129ca949ad6b9d75e2`. No further code change or commit was needed. No push, ticket edit, live-board restart, or live database change was made.

## Changes

Merge resolutions:

- `assets/css/app.css:64`: the row action column accommodates three 32 px controls with gaps, without increasing row height. Kept main's narrow-width sizing and pin styles.
- `lib/foreman_web/live/sessions_live.ex:684`: Pin, Peek and Focus share the existing action area in both ordinary and pinned tree rows.
- `lib/foreman_web/session_grid.ex:38`: kept Pin and Peek together; preserved main's ID prefixes so pinned and ordinary cards can show the same session without duplicate IDs.

Polish:

| Before | After | Why |
| --- | --- | --- |
| Four stacked header lines | Identity and actions on one row, shared status below | The live header is 85 px at 1440 rather than about 165 px. |
| Bare action text | Board outline buttons; x icon with title and accessible name | Actions read as controls. |
| A partial first output line | Whole 18 px lines, padding outside the scrolling body | The first line is intact while following the bottom. |
| Container focus outline | No container outline; control focus styles retained | Removes the blue border without hiding button focus. |

Implementation: `lib/foreman_web/live/peek_live.ex:117`, `assets/css/app.css:107`, `assets/js/panels.js:66`. Actions wrap at 820 and 390. Focus failure feedback has its own row.

The rule-made waiting card already uses `CardSource.row`, so it inherits the Asked by peek control. Added a regression test rather than another handler (`test/foreman_web/live/peek_live_test.exs:50`).

## How a page opens the peek

Use `ForemanWeb.Panels.button` with `id`, `session_id`, and `name`, or dispatch:

```elixir
JS.dispatch("foreman:panels", detail: %{event: "peek", id: session.id})
```

The shared hooks are installed by `ForemanWeb.RequestCount`; the layout receives `socket` and `panels`. A separate `PeekLive` child owns the reader. Page code needs no pane-reading callbacks. Replacement mounts a fresh child, so an old async capture cannot become the new session's output.

The existing immediate-read behavior on reopen, visibility restoration and retry is unchanged, as Ryan decided. Regular polling remains at one second. No machine changed in this round.

## Acceptance evidence

Paths below are in this worktree unless prefixed with `evidence/`, which is relative to this report.

| Acceptance | Evidence |
| --- | --- |
| Open a peek from a card with typed text; output within 2 seconds; Esc keeps the card and text | `test/foreman_web/live/peek_live_test.exs:235`; `evidence/r2-browser.log:1` records 115 ms and changing output; `:4` proves Esc, draft retention and restored focus. `evidence/r2-interactions.log:1-6` repeats draft checks at every size/theme. |
| Read only while open and visible; stop within 2 seconds | `test/foreman_web/live/peek_live_test.exs:19` observes capture calls and no further reads for 2.1 seconds after hiding/closing. Shared cadence: `test/foreman_web/pane_reader_test.exs:21`. |
| Sessions and Needs you reload a peek; Back closes it; stale ID shows not found | `test/foreman_web/live/peek_live_test.exs:130` and `:102`; real Back/reload at `evidence/r2-browser.log:5-6`. |
| Every body state has a LiveView test | Loading/live `peek_live_test.exs:19`; saved `:75`; tmux error retaining old output `:109`; empty ended `:266`; not found `:102`. All passed in the final gate. |
| No own-session Peek; another session gets its own reader | `peek_live_test.exs:168`; replacement shutdown `:184`; blocked async capture isolation `:203`. |
| Peek and Focus do not make rows taller | `evidence/r2-browser.log:8-9`: 46 px with and without Peek. Pinned/tree/grid tests at `peek_live_test.exs:143` and `:156`. |
| Focus stays inside and returns to the opener | `evidence/r2-browser.log:3-4` cycles Tab and Shift+Tab and checks the opener after Esc. |
| Required UI states at 1440 and 820, light/dark | All six size/theme screenshot sets below passed `verify ui`, including 390. `evidence/r2-screens.log:1-7`, `evidence/r2-grid-screens.log:1-6`. |

Additional checks: outside close, Open page navigation, Waiting strip and Esc before the document panel (`evidence/r2-browser.log:7-14`). The header's controls and coordinator context have a LiveView test at `peek_live_test.exs:40`.

## Screenshots

Each folder contains live tree, saved ended, empty ended, tmux error, loading, not found, open card, grid, closed tree controls, pinned peek, and a card with typed text:

- `evidence/r2-screens-1440x900-light/`
- `evidence/r2-screens-1440x900-dark/`
- `evidence/r2-screens-820x1180-light/`
- `evidence/r2-screens-820x1180-dark/`
- `evidence/r2-screens-390x844-light/`
- `evidence/r2-screens-390x844-dark/`

I inspected every state in the twelve `r2-states-<size>-<theme>-<0|1>.png` sheets, plus the corrected `evidence/r2-tree-controls.png` and the full-size typed-card image. The first closed-tree captures caught the initial connection state; they were retaken after waiting for visible rows. The corrected shots show Pin, Peek and Focus together. The panel covers the content at 820 and dims/blocks the nav. At 390 it fits the viewport. Full-page screenshots include underlying content below the viewport, not additional panel height.

Every explicit UI run is clean: no console/page/network/HTTP errors, LiveView connected. Disabled-control contrast warnings remain warnings. The matrix run also exits 0. Explicit runs use `phx:theme` because the matrix tool sets ReportSystem's theme names. Grid uses the existing isolated browser storage file with the grid preference. Typed-card screenshots supplement `verify ui` with actual fill/click/Esc actions.

`evidence/r2-interactions.cjs` asserts whole-line height, zero vertical padding inside the scroller, bottom-follow after output changes, no container outline, pinned/grid entry, and retained input value. All six cells pass.

## Tests and final gate

Mix ran only in this worktree, with shims removed from PATH, `MIX_TEST_PARTITION=peek`, and `TMPDIR=/private/tmp/peek/`. OTP is 29; there is no `.tool-versions` file. Both isolated test and preview databases were migrated.

The initial full-suite attempt could not compile unresolved merge markers (`evidence/r2-before-resolution.log`). After resolving those markers, the pre-polish baseline ran: 2246 tests, 27 failures. Its sorted failure list exactly matches the original base at `7c8b917`.

```text
Merge-focused suites                         28 tests, 0 failures
Final peek/output/session/card suites        180 tests, 0 failures
Final full suite                             5 properties, 2249 tests, 27 failures
comm -3 original-base final failure lists     empty
mix compile --warnings-as-errors             exit 0
mix format --check-formatted                  exit 0
mix precommit --max-cases 4                   exit 1: existing operator_path finding
Exact-base hygiene scan                      %{operator_path: 1}
Python script tests                          24 tests, OK
git diff --check                             exit 0
verify ui matrix and explicit runs           exit 0
verify css-tokens, polish                     clean: 18 tokens, 1 dynamic skipped
walkthrough check / record                   exit 0 / exit 0
```

Full output: `evidence/r2-final-gate.log:1`, `r2-final-tests.log`, `r2-base-hygiene.log`, `r2-failure-delta.txt`. An intermediate full run had the known PaneEnvironment flake. PaneEnvironment, CoordinatorIntegration and CLITransport each passed alone (`r2-flake-reruns.log`); the final full run returned to exactly the original 27 failures.

The whole-branch CSS scan checks 190 tokens, skips 11 dynamic tokens and flags only `grid-` at `session_grid.ex:39`. This is an ID prefix, not a CSS class. Direct source inspection and a typed classification confirm the scanner false positive. The scan was rerun using this worktree's versioned Tailwind binary; no installation was needed.

Failing-first header evidence is `evidence/r2-header-red.log`; the corrected suite passes in `r2-polish-green.log`. Rule-card behavior was already present after the merge and its new test passes unchanged.

## Review

Standards, Spec and Risk ran sequentially against the requested base, including the uncommitted polish, without subagents. Notes: `evidence/r2-review-standards.md`, `r2-review-spec.md`, `r2-review-risk.md`.

- Standards: no Critical or Important findings. Panel transitions still use the declared machine; reader behavior is unchanged.
- Spec: resolved the pinned-row entry gap and all four polish items. No later epic features were added.
- Risk: fixed overlapping Focus failure feedback. The 180-test gate and live browser checks prove reader isolation and page-state retention. `PaneReader` and its existing output tests have no diff from the requested base.

No Critical or Important finding remains for this ticket. Unrelated feature internals imported from main were not re-reviewed as new designs. No follow-up ticket was created.

## Try it

Refreshed after the coordinator's final merge, at `48459de1f6004193d8fb24129ca949ad6b9d75e2`. There were no conflicts, and the worktree remains clean. Stopped preview PID 82191 by PID and kept all scratch panes running. Both preview and isolated test migrations report up to date.

Focused result on this HEAD: **180 tests, 0 failures**, recorded in `evidence/try-it-2-focused.log`. An initial invocation retained `PREVIEW=1` and failed 18 action tests because preview mode blocks those actions. Rerunning with the isolated test environment passed without code changes. The initial diagnostic is retained in `evidence/try-it-2-preview-env-tests.log`.

Tree, pinned row, grid and Asked by entry points passed in all six width/theme cells, including output updates and Esc draft retention. Evidence: `evidence/try-it-2-checks/result.log:1-6`. The refreshed walkthrough passed all six steps. I inspected `evidence/try-it-2/contact.png`.

- URL: **http://localhost:4818** (fresh health check: HTTP 200).
- Preview BEAM PID: **84196**.
- Scratch tmux server PID: **66544** (`peek-scratch` only).
- Printing pane shell PID: **66693**, pane `%0`; a line prints each second.
- Idle pane PIDs: **66695, 66698, 66700, 66702, 66704, 66706, 66710, 66712, 66714**.
- Log: `/private/tmp/peek/try-it-2-preview.log`.
- Environment: `FOREMAN_SESSION=try-it-fm-df9.2`, `PORT=4818`, `PREVIEW=1`, `FOREMAN_ROLE=web`, database `foreman_peek_preview`, scratch config `/private/tmp/peek/config`, both sockets `peek-scratch`, stub `pi` and `claude` first on PATH.
- Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-df9.2/walkthrough.json`.
- Successful video: `/Users/ryanmessner/dev/foreman/builds/fm-df9.2/evidence/try-it-2/page@82e0afcdab8607e0310b40ad2faf8d5f.webm`.

```sh
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-df9.2/walkthrough.json \
  --url http://localhost:4818 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-df9.2/evidence/try-it-2
```

All six steps passed. Recording output: `evidence/try-it-2-record.log`. The first two checks require different last-line parity, so frozen output cannot pass both. The recorder has no keypress action: it clicks Close and tells Ryan to try Esc. Separate browser checks execute Esc and assert the draft's value; the recording checks that the text box is present and shows the retained draft. Earlier failed recordings are retained but are not the successful video above.

To stop, confirm the PIDs still identify these processes, then stop only these PIDs:

```sh
ps -p 84196,66544,66693,66695,66698,66700,66702,66704,66706,66710,66712,66714 -o pid=,ppid=,command=
kill -TERM 84196 66693 66695 66698 66700 66702 66704 66706 66710 66712 66714 66544
```

## Board delivery

The best-effort report sender refused the event because the ticket is already in `reported`. It printed `next: foreman review fm-df9.2`. I did not retry or fabricate a transition. The coordinator can read this report directly and begin review.

## Limits

Native OS background-tab visibility and a physical terminal-client focus switch were not exercised. Fake-runner visibility/shutdown tests and existing Focus controls are reused. The original 27 test failures and hygiene finding remain. Separate browser assertions cover Esc and the retained draft value.
