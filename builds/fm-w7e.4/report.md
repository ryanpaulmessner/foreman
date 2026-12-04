# fm-w7e.4 report

Ready for coordinator review. No commit, push, ticket change, live-board change, or `foreman_dev` access. Branch `feat/status-line`, base `2f9da57d55bc178f79cdf2fb51ee986cf39e16a9`, all changes uncommitted.

Focused suites pass: **414 tests, 0 failures**. The full suite has the base's 27 failures and no new ones, after one known flake passed alone. `mix precommit` stops at the same `operator_path` hygiene finding as the pinned base.

Paths under `evidence/` are beside this report. Other paths are relative to the worktree.

## What changed

- **Status line evidence** (`lib/foreman_web/session_state.ex`). `view/2` ends a live session's second line with the signal from `status_signal`. Ended and parked sessions have no evidence part. The Sessions tree, pinned rows, grid cards, and session page all use this one function. Copy follows the brief: `screen` for screen Working and Idle, `seen on screen` for a rule wait, `terminal title` for a spinner title, `reported by the agent`, and `activity rule`.
  - Prompt rule: `Permission prompt · 2 min ago · seen on screen` (or `Question · …`).
  - Screen: `[Round N ·] for 2 min · screen`.
  - Title: `[Round N ·] for 2 min · terminal title`.
  - Report: `for 2 min · reported by the agent`.
  - Activity rule: `[Round N ·] output 2 min ago · activity rule`.
  - Existing details stay ahead of the evidence: snooze time, parent ended, In review handoff, and open-card count.
- **Pane cannot be read**: `<Last status> · Status from <time>. The board cannot read this pane now.` On the session page this shows when tmux does not answer or the page's `PaneReader` capture fails, using its existing `tmux_error`/`retrying` states. On the Sessions page it shows on tree and pinned rows when `SessionsConnection` is `tmux_error`. The time is the row's `last_seen_at`. It replaces the old `not checked since` text.
- **Idle badge** has a neutral fill (`bg-sunken`). The badge wrapper wraps (`flex-wrap`), and the badge stays the first item.
- **Rule-made card panel** (`lib/foreman_web/live/session_live.ex:812`). A session whose open card has `source: rule` gets `It shows a permission dialog.` or `It asks a question with options.`, then `Answer it in the terminal. The board does not type this answer.`, with one filled Focus terminal button (`:523`). Hook cards keep their old panel and Answer on the card.
- **`foreman session explain <name> [--json]`**. The new `lib/foreman/session_explain.ex` is a board read. It returns the stored status and kind, the signal and its order number, the rule id, the pane title, and the current screen lines of the region that rule reads (`SessionStatusRules.read_region/2`). It does not recompute or apply a decision. It writes no row, receipt, or card. `AgentCommands` runs it without a receipt. `CLITransport` treats it like `show`/`ls`: when the board does not answer, the result is `kind: unavailable`, "command was not queued", and nothing goes to the spool. Unknown or ended names return `unknown_session`. An unreadable pane returns `tmux_unavailable`. `--file` keeps the offline form. The signal-order function moved into `SessionExplain.decorate/2` so both forms number signals the same way.
- **Help**: `lib/foreman/cli_help.ex:172` lists the live form. `docs/sessions/bb-cli.md` was regenerated with `MIX_ENV=test mix foreman.cli.docs`.

There is no lifecycle, monitor, migration, rule-card, or Pi change. No `Foreman.Fsm` machine changed, so no machine docs were regenerated. The Sessions row change is limited to the status projection: `pane_unreadable` is set on row facts.

## Acceptance evidence

| Ticket acceptance | Evidence |
|---|---|
| LiveView test per state, with its copy, on the session page and a Sessions tree row: rule matched | `test/foreman_web/live/session_evidence_test.exs:161` |
| Screen working, screen idle, agent report, activity rule, terminal title (session page and tree) | `test/foreman_web/live/session_evidence_test.exs:15`–`:22` (one test per signal) |
| The pane could not be read | Tree, pinned row, and session page: `session_evidence_test.exs:83`. A failed capture while tmux listing works: `:64` (`Status from 2 min ago. The board cannot read this pane now.`). Existing controls test updated: `test/foreman_web/live/session_controls_live_test.exs` |
| Dead session: no evidence part | `session_evidence_test.exs:53` |
| Idle neutral fill; status first when the line wraps | `session_evidence_test.exs:44`. Screenshots at 820 and 390 below show the badge first with the line wrapped under it |
| Rule-made card panel: copy and the one Focus terminal button | `session_evidence_test.exs:109`–`:113` (permission and question). The panel contains no Answer button |
| Hook-made card unchanged | `session_evidence_test.exs:141` |
| Evidence keeps snooze, review handoff, and card details | `test/foreman_web/session_state_test.exs:14`, `:27`, `:32`; parent ended in `test/foreman/session_lifecycle_context_test.exs:320` |
| `session explain <name>` names the signal and prints the matched lines | Board read: `test/foreman/session_explain_test.exs:28` (rule `bash_permission`, order 3, title, `Do you want to proceed?` line; row and receipt count unchanged). CLI text and `--json`: `test/foreman/session_explain_cli_test.exs:54` |
| Explain is not queued when the board is down | `session_explain_cli_test.exs:86` (spool function fails the test if called) |
| Explain refusals: unknown, ended, unreadable | `session_explain_test.exs:5`, `:17` |
| Help table lists the live form | `test/foreman/cli_help_test.exs:236`; the generated-reference check in the same file passes |
| `verify ui` screenshots, session page and Sessions page, 1440 and 820, light and dark, before and after | Below |

Failing-first logs: `evidence/red-rule.log`, `red-signals.log`, `red-fill.log`, `red-unread.log`, `red-panel.log`, `red-cli.log`, `red-board.log`, `red-help.log`, `red-capture.log`, `red-snooze.log`, `red-review.log`, `red-pinned.log`. Green reruns: `green-*.log` and `final-focused.log`.

## Screenshots

The preview ran on port 4824 against `foreman_status_line_preview`. It used `FOREMAN_CONFIG_DIR=/private/tmp/status-line/config`, `tmux -L status-line-scratch` for both sockets, and stub `claude` and `pi` first on PATH. Scratch panes replay saved Claude screens from `test/fixtures/session_status`. The seeded rows are Permission (rule), Question (rule), Working (rule `working`), Idle (screen), Agent report (report), Activity (activity), Unreadable (pane `%999` does not exist), and Ended. Each wait row has a rule-made card. "Before" ran the pinned base's three UI modules on the same data.

The data are about 17 hours old in the later captures because the build paused at a usage limit. The copy is the same.

| Set | Folders (each has the Sessions page, then every session page) | Result |
|---|---|---|
| Before, 1440x900 and 820x1180, light and dark | `evidence/before-<size>-<theme>-tree/` | All clean |
| After, tree and all session pages, 1440x900, 820x1180, 390x844, light and dark | `evidence/after-<size>-<theme>-tree/` | All clean, computed theme matches |
| After, grid | `evidence/after-<size>-<theme>-grid/` | All clean |
| After, tmux down on the Sessions page | `evidence/unreadable-<size>-<theme>/` | All clean |
| After, ended row shown (tree and grid) | `evidence/ended-<width>-<theme>-{tree,grid}.png` (Playwright, all three widths) | Inspected |

I looked at every set, using contact sheets in `evidence/inspection/` and several full images. Findings:

- Before: Idle has no fill and no evidence. After: every live row and session page ends with its signal, and Idle has a grey fill in light and a dark fill in dark.
- At 820 and 390 the long Permission line wraps under the badge. The badge stays first. The session name and kind move to the next line, which the design pack accepted.
- The rule-made panels show the two lines and one filled Focus terminal button.
- The Unreadable page shows the stale line and the existing "Cannot read the terminal" output banner. With tmux down, every tree row shows the stale line.
- No console, LiveView, network, or layout findings. CSS tokens: 12 checked, no findings (`evidence/css-final.log`).

Tooling note: `verify ui` keeps only one `--local-storage` value. My first dark captures were therefore light, and I replaced them. Grid captures used a scratch `HOME` whose verify auth-state file seeds `foreman:sessions-view=grid`. They used no real sign-in.

## Review (sequential, no subagents)

Each axis is in `evidence/review-*.md`.

- **Standards.** No Critical or Important finding. I added the read contract doc on `SessionExplain.read/1`. A literal label in the class list tripped `verify css-tokens`, so I moved it to an assign.
- **Spec.** Important, fixed: evidence replaced the snoozed card's return time; a failed capture with working tmux kept the normal line; the stale time used the last tmux listing instead of the row's observation time. Copy follows the brief (`screen`) where the checked-in UI table still says `seen on screen` for idle.
- **Risk.** Important, fixed: evidence overwrote the In review handoff and the open-card count; pinned rows lacked the unreadable line. The safety fact is that explain is a pure read. Proof level 4: a database-backed test compares the whole row and the receipt count, and the CLI test fails on any spool attempt.

Left open, minor:

- On the rule-card session page, the row controls under the panel still include the existing **Answer on the card** link to the Needs you card. The brief said not to change rule-card behaviour beyond checking the panel, and the panel itself has the one button. Removing the row link is a coordinator call.
- `explain` lines are the region read **now** by the stored rule, not a saved copy of the screen that made the decision. This is documented on `SessionExplain.read/1`.

## Final gates

Environment: OTP 29 (no `.tool-versions`), `MIX_TEST_PARTITION=status-line`, `TMPDIR=/private/tmp/status-line/`, PATH without Pi shims, `--max-cases 4`. The test database was created and migrated before the baseline. No mix command ran in `~/dev/foreman`.

| Gate | Result |
|---|---|
| Base full suite before edits | 5 properties, 2232 tests, 27 failures (`evidence/base.log`, `base-failures.txt`) |
| Final full suite | 5 properties, 2253 tests, 28 failures (`evidence/final2.log`) |
| Extra failure | `PaneEnvironmentTest` only. It passes alone: 1 test, 0 failures (`evidence/pane-final.log`) |
| `comm -3` of base vs final, without that flake | Empty (`evidence/comparison.log`) |
| CoordinatorIntegration and CLITransport alone | 16 tests, 0 failures (`evidence/other-flakes-final.log`) |
| Focused: explain, CLI help and transport, session LiveViews, state, tree, lifecycle, status, report, locked reply | 414 tests, 0 failures (`evidence/final-focused.log`) |
| Compile with warnings as errors, format, `git diff --check` | Exit 0 each (`evidence/gate.log`) |
| Python tests | 24 tests OK (`evidence/python.log`) |
| `mix precommit --max-cases 4` | `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit-final.log`). The same scan over the pinned base's blobs gives the same result (`evidence/base-hygiene.log`). Later precommit steps were run separately above |

No source file changed after the final full run.

## Try it

Preview running from this worktree's uncommitted tree, left running for Ryan: **http://localhost:4824/sessions**.

- Preview BEAM PID **1744**. Launcher `/private/tmp/status-line/preview.exs`, log `/private/tmp/status-line/preview-final2.log`. Env: `PORT=4824 PREVIEW=1 FOREMAN_ROLE=web`, database `foreman_status_line_preview`, config `/private/tmp/status-line/config`, both tmux sockets `status-line-scratch`. Runtime workers (monitor, Oban) are off, so the seeded statuses stay fixed. No real board asks.
- To show the tmux-down state on the Sessions page: `touch /private/tmp/status-line/tmux-down`. Remove the file to recover.
- Scratch tmux server PID **92708**. Replay panes `%0` 92858, `%1` 92868, `%2` 92880, `%5` 92911, `%6` 98270, `%7` 98281 (Python, no tokens).
- Live explain was not run against the preview. It needs a board token, and the brief allows no real board asks. Tests cover the board read and the CLI.

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-w7e.4/walkthrough.json`. It has six steps: tree evidence, Idle fill, ended session, permission panel, question panel, and unreadable pane. `check`: valid, 6 steps. `record` exit 0, all checks passed:

`/Users/ryanmessner/dev/foreman/builds/fm-w7e.4/evidence/try-it/page@2557c8ab4dde2a29e6c27fa661b1fd8f.webm`

I inspected the frames (`evidence/try-it/frames.png`). The narration panel moves left on the tree, so it does not cover the status column, and right on session pages. I replaced the ended-filter checkbox step with the ended session page because the panel blocked the checkbox click.

Stop after Ryan finishes. Check the PIDs first, then stop by PID only:

```sh
ps -p 1744,92708 -o pid,command
kill 1744
kill 92858 92868 92880 92911 98270 98281
kill 92708
```

## New work to file (not created)

- Decide whether a rule-card session should drop the row-level **Answer on the card** link.
- `docs/specs/session-status.md` UI table still reads "Idle · for <time> · seen on screen" and "terminal title" for working. Align it with the brief's `screen` wording.
- `verify ui` accepts only one `--local-storage` pair. Repeated flags silently keep the last one.

## Round 2

The coordinator's two requests are done. The final tree also merges the newest `origin/main` (`9ebb867`, Ask on a card waits in a queue). On that tree the full suite fails on exactly the 27 tests in `/private/tmp/main-health/a.txt`: no new failures and none missing. The preview, walkthrough and screenshots below all come from that final tree.

### Commits

- `aed7027` WIP fm-w7e.4: status line evidence and live session explain (the whole round 1 tree).
- `216f26a` merges `origin/main` at `facfb48` (last screen and peek panel). The merge had no conflicts.
- `945293d` merges `origin/main` at `9ebb867`. It had no conflicts and brings one migration (`20261203220145`), applied to the test database and the preview database.
- I made no other commit. The round 2 changes are uncommitted for your final commit: `lib/foreman_web/live/session_live.ex`, `test/foreman_web/live/peek_live_test.exs` and `test/foreman_web/live/session_evidence_test.exs`.

### (1) Peek header

`ForemanWeb.PeekLive` builds its header from `SessionState.view(AgentSessions.label_facts(row))`, so the evidence part came through the merge with no code change. For an ended row it blanks the second line, so an ended peek has no evidence part. The ended session page also has none (round 1 test `session_evidence_test.exs:53`).

New tests:
- `test/foreman_web/live/peek_live_test.exs:40`: a working session's peek shows `Working` and `for 2 min · screen`.
- `peek_live_test.exs:57`: an ended session's peek shows `Ended` with no `screen` or `activity rule`.

Both passed on first run: the merge already provided the behaviour, and each one checks a selector and copy that this branch added.

Left as is: when the peek's own capture fails, the peek keeps its existing "Cannot read the terminal" banner and does not switch its header to the "Status from …" line. That would be a peek change, which was not asked for.

### (2) No Answer on the card for rule-made cards

`session_live.ex:254` and `:260`: the row controls drop `:answer` when the open card has `source: rule`. The panel's primary button uses the same `rule_card?/1` (`:527`). Hook cards keep the link.

Tests:
- `session_evidence_test.exs:138`: no `#session-control-answer` and no `#session-answer` for rule permission and question cards. These failed first in `evidence/r2-red.log` (2 failures) and pass in `r2-green.log`.
- `session_evidence_test.exs:162`: a hook permission card keeps `#session-control-answer`.

### Gates on the final tree (`945293d` plus the uncommitted round 2 edits)

| Gate | Result |
|---|---|
| Focused suites (explain, CLI help and transport, all session LiveViews, state, tree, lifecycle, status, report, locked reply) plus peek, panels, capture policy, session captures, exit launch, Needs you, pane reader, card ask, card questions, card question queue | 544 tests, 0 failures (`evidence/r3-focused.log`) |
| Full suite | 5 properties, 2320 tests, 27 failures (`evidence/r3-full.log`) |
| `comm` against `/private/tmp/main-health/a.txt` | No failure missing from that list and no extra one (`evidence/r3-failures.txt`) |
| Compile with warnings as errors, format, `git diff --check` | Exit 0 each (`evidence/r3-gate.log`) |
| `mix foreman.hygiene` | `%{operator_path: 1}`, the same finding as the pinned base |
| CLI docs regenerated | No change |

On the earlier merge (`216f26a`), the same checks gave 515 focused tests with 0 failures, and a full suite of 2304 tests whose 27 failures were exactly those in `a.txt` (`evidence/r2-*.log`).

### Try-it preview (final tree)

- Preview BEAM PID **70830**, started **2026-12-04T16:22:38Z** from the final tree (`945293d` plus the uncommitted round 2 edits). URL: **http://localhost:4824/sessions**. Log: `/private/tmp/status-line/preview-r3.log`.
- Fresh database `foreman_status_line_preview_r3`, seeded with states one minute old at start. Same environment as before: `PREVIEW=1`, `FOREMAN_ROLE=web`, config `/private/tmp/status-line/config`, both sockets `status-line-scratch`, stub agents first on PATH. Runtime workers are off. No real board asks.
- Earlier previews 1744 and 23710 were stopped by PID. Their databases `foreman_status_line_preview` and `foreman_status_line_preview_r2` are still there.
- Scratch tmux server PID **92708**. Replay panes `%0` 92858, `%1` 92868, `%2` 92880, `%5` 92911, `%6` 98270, `%7` 98281.
- `touch /private/tmp/status-line/tmux-down` shows the "cannot read" state on the Sessions page. Remove the file to undo.

Walkthrough `/Users/ryanmessner/dev/foreman/builds/fm-w7e.4/walkthrough.json` has seven steps and uses this preview's ids. Step 3 peeks at the Working session (`#peek-<id>`, check `#peek-state-second`). `check`: valid. `record` exit 0, all checks passed:

`/Users/ryanmessner/dev/foreman/builds/fm-w7e.4/evidence/try-it-r3/page@8b0e9fe47fe353fed34af4304e1e5032.webm`

I inspected the frames in `evidence/try-it-r3/frames-1s.png`:
- The peek header reads `Working · for 1 min · screen`.
- The permission page row has Park and Stop but no Answer on the card.
- The ended page and the unreadable page read as in round 1.

The earlier `try-it-r2` recording was made before the `9ebb867` merge. It is superseded.

### Screenshots of the changed states (final tree)

Each folder is `evidence/r3-<size>-<theme>/` for 1440x900, 820x1180 and 390x844, light and dark. Each has the working peek (`/sessions?peek=<id>`), the ended peek, the Permission and Question session pages, and the ended session page.

All six `verify ui` runs are clean, with 0 findings, and the computed theme matches. I looked at all of them through `evidence/inspection/r3-*.png`:
- The working peek header ends in `· screen`.
- The ended peek and ended page show no signal.
- The rule-card pages show the panel with Focus terminal, and the row below has Park and Stop only.

The `r2-*` folders hold the same states from before the `9ebb867` merge.

### Stop after Ryan finishes

Check the PIDs first, then stop by PID only:

```sh
ps -p 70830,92708 -o pid,command
kill 70830
kill 92858 92868 92880 92911 98270 98281
kill 92708
```

### Still open

- The spec UI table wording (`seen on screen` versus `screen` for idle). Its file is unchanged.
- `verify ui` accepts only one `--local-storage` pair.
- The peek does not show the "Status from …" line when its own capture fails (see (1)).

## Try it on c2a6d03

The coordinator committed round 2 and merged `feat/keys` (`339ba85`). HEAD is `c2a6d03`. I made no commit and no source change, and the worktree is clean.

- Preview BEAM PID **84529**, started **2026-12-04T16:26:52Z** from HEAD `c2a6d03`. URL: **http://localhost:4824/sessions**. Log: `/private/tmp/status-line/preview-r4.log`.
- Database **`foreman_status_line_preview_r4`**, a fresh seed with states one minute old at start. Assets were rebuilt from this tree. The environment is unchanged: `PREVIEW=1`, `FOREMAN_ROLE=web`, config `/private/tmp/status-line/config`, both sockets `status-line-scratch`, stub agents first on PATH. Runtime workers are off. No real board asks.
- Preview 70830 was stopped by PID. The scratch tmux server (PID **92708**) and its replay panes are unchanged.
- The walkthrough uses this seed's ids. `check`: valid, 7 steps. `record` exit 0, all checks passed: `/Users/ryanmessner/dev/foreman/builds/fm-w7e.4/evidence/try-it-c2a6d03/page@3da3c2ff05db82d5ea15370c17f96a32.webm`. Frames: `evidence/try-it-c2a6d03/frames-1s.png`.
- Status line check: one `verify ui` run on `/sessions` and the Permission session page at 1440x900, light. Both pages are clean (`evidence/c2a6d03-1440x900-light/`). I looked at both:
  - The tree rows still read `output 1 min ago · activity rule`, `for 1 min · reported by the agent`, `for 1 min · screen` and `Permission prompt · 1 min ago · seen on screen`.
  - The Idle badges keep the grey fill.
  - The new keys merge adds the row Peek buttons and does not touch the status line.
  - The Permission page shows the dialog panel with one Focus terminal, and Park and Stop below with no Answer on the card.
  - The recording frames show the same for the peek, ended, question and unreadable steps.

Stop after Ryan finishes. Check the PIDs first, then stop by PID only:

```sh
ps -p 84529,92708 -o pid,command
kill 84529
kill 92858 92868 92880 92911 98270 98281
kill 92708
```
