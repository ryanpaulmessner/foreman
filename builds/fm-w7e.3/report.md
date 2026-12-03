# fm-w7e.3 report

Latest result: [Try it](#try-it) below covers the snooze merge and the running preview. Round 2 supersedes the original card layout.

Implemented in `feat/rule-card`, against `dd4b5066cf5cccd79fbbfa3f4640ccd58312daed`. No commits, pushes, ticket edits, or live-board changes.

The focused gate passes **241 tests**. The final full suite has **27 failures**, exactly the baseline's failure names. `mix precommit` stops at the same existing hygiene finding. The real Claude permission check opened one card in **1.879 seconds** and closed it **6.107 seconds** after the terminal answer.

## Changes

- `lib/foreman/session_targets.ex` adds `pane_pid` to the existing external pane listing. It makes no extra tmux call.
- `lib/foreman/session_waiting.ex:127` creates a rule-owned session-waiting card only when the session has no open card. It stores `source: rule`, `rule_id`, `pane`, and `pid` in the existing facts map. It stores no screen digest.
- `lib/foreman/session_status_observer.ex:108` confirms absence by exact rule id, per card, through `SessionStatusConfirmation`. One absent read forces another capture. A returning match resets confirmation.
- `lib/foreman/agent_sessions.ex:469` opens and closes cards inside the existing observation transaction. The stale-observation guard also checks project and ticket.
- The digest reconcile excludes rule cards. A separate liveness check closes their cards after a registered session ends or moves, without capturing its screen.
- Needs you uses the existing card layout, the approved permission/question copy, and Focus terminal. There are no terminal-answer inputs or option buttons. The existing generic card-note field remains.

There is **no migration**. The new facts fit the existing `approval_requests.facts` JSONB column. Neither the SessionLifecycle nor Request machine changed, so no machine docs need regeneration.

### How the sources meet

Hook, report, and rule cards are all `session_waiting` requests linked by `agent_session_id`. The rule path checks **all** open cards under the project and session locks. An existing hook card, report card, or unrelated approval prevents a new rule card.

Permission rules use `reason: permission`; question rules use `reason: input`. A report can reuse a matching rule card without changing its id. Adoption changes its source to `report` and removes `rule_id`, so later consumers cannot mistake it for a rule-owned card. The existing report and hook close paths remain in place.

The lock order remains **project advisory lock, session-name advisory lock, session row lock**. Nested Requests calls take the already-held project lock. The new liveness cleanup runs after registry reconciliation, outside its session-row transaction. This work does not claim to fix the existing 40P01 deadlocks.

## Acceptance evidence

Paths below are relative to this worktree. `evidence/` is beside this report.

| Ticket acceptance | Evidence |
| --- | --- |
| A manually started, registered Claude with a ticket opens one card within 5 s and closes it within 10 s after a terminal answer | `evidence/real-proof.log:1`, `evidence/proof.py:1`; opening facts and identity at `test/foreman/session_status_monitor_test.exs:77` |
| A redraw neither closes the card nor makes another | `test/foreman/session_status_monitor_test.exs:77` |
| A board-launched session gets no rule card; an existing hook card stays the only card | Board-server exclusion at `test/foreman/session_status_monitor_test.exs:219`; hook/report deduplication at `:153` |
| A session with no project and ticket gets no card and still waits | Permission and question cases at `test/foreman/session_status_monitor_test.exs:62`; rendered waiting labels at `test/foreman_web/live/session_live_test.exs:140` |
| Focus terminal, no answer box | Both card kinds and exact copy at `test/foreman_web/live/needs_you_live_test.exs:34`; screenshots below |

Additional checks:

- Two absent reads, with a match between absences: `test/foreman/session_status_monitor_test.exs:95`.
- Changing to another permission rule closes the original card only after two reads: `:113`.
- Digest reconciliation never captures or closes a rule card: `:134`.
- Missing-pane cleanup: `:181`.
- A capture cannot write to a changed project: `:196`.
- Report adoption preserves the card id and removes rule ownership: `test/foreman/session_report_test.exs:37`.
- The existing zero-update, capture-cache, report-race, lifecycle, request, and OS-notification checks remain green in the focused gate.

Failing-first logs cover closure, UI copy, the session-name heading, missing-pane cleanup, and report adoption: `evidence/red-close.log`, `red-ui.log`, `red-title.log`, `red-end.log`, and `red-adopt.log`. The first opening-test attempt lacked its ticket fixture; `red-open.log` is retained but is not claimed as valid failing-first proof of card creation. The corrected opening test then exposed the digest reconcile closing and recreating the card, which the rule exclusion fixed.

## Real Claude check

Claude Code **2.1.335** ran in manual mode in `/private/tmp/rule-card/claude-work`, on `tmux -L rule-card-scratch`. It had no Foreman hooks. The preview registered its pane against scratch ticket `s-3`. The probe sampled the actual pane and the preview database, rather than a fake runner.

- Permission visible: `2026-12-03T19:58:57.410559Z`.
- One pending card observed: `19:58:59.289303Z`, **1.879 s** later.
- Terminal answer sent: `19:58:59.368337Z`.
- Card superseded: `19:59:05.475332Z`, **6.107 s** later.

The card count was one. The prompt capture is `evidence/real-permission.txt`. The timing script and complete log are `evidence/proof.py` and `evidence/real-proof.log`.

## Browser evidence

The preview used port **4816**, database **foreman_rule_card_preview**, a scratch Foreman config, and `rule-card-scratch` for both sockets. Stub `claude` and `pi` executables came first on the preview's PATH. The real check used Claude's full installed path and a separate scratch Claude config.

All **24 screenshots were opened and inspected**. Each folder below contains these four files:

1. `01-needs_you_card_c08aeaf9_ddca_47bc_8ba8_1.png`: permission card open.
2. `02-needs_you_card_dfd72133_8863_418b_add5_3.png`: question card open.
3. `03-sessions.png`: both sessions show Waiting on you.
4. `04-sessions_e8cf983b_8b57_42b1_9ce6_1d0e0a2.png`: permission session detail.

| Viewport | Light folder | Dark folder |
| --- | --- | --- |
| 1440x900 | `evidence/ui-1440x900-light/` | `evidence/ui-1440x900-dark/` |
| 820x1180 | `evidence/ui-820x1180-light/` | `evidence/ui-820x1180-dark/` |
| 390x844 | `evidence/ui-390x844-light/` | `evidence/ui-390x844-dark/` |

Each run reports clean browser, LiveView, network, and layout checks. Existing muted-text and disabled-control contrast warnings remain. Explicit viewport runs used `--local-storage phx:theme=light|dark`, as the brief requires, rather than verify's ReportSystem-specific `ihs-*` theme override.

The new card copy and button fit all widths. The mobile app shell still places its full navigation above the content, and the Sessions table scrolls horizontally. Those existing layout choices were not changed. The session detail still has its existing "Answer on the card" link and old next-step copy; the later status-line ticket owns that panel and can use `source` and `rule_id` now.

## Sequential review

Reviewed Standards, then Spec, then Risk against the pinned base and working tree. No subagents ran. The review files are under `evidence/review-*.md`.

- **Standards:** no Critical or Important finding. Left one minor observation about the size of `observe_status`'s argument list.
- **Spec:** fixed the UUID heading found in the first screenshots. The card now displays the registered session name. Final screenshots confirm it.
- **Risk:** fixed abandoned rule cards after a missing pane and stale `rule_id` after report adoption. Liveness reconciliation reloads source/state under the project lock. The stale-project guard prevents taking a different project's lock after locking the session row.

After these fixes, the focused and full gates were rerun. No Critical or Important code finding remains. No new ticket is requested. Existing session-panel copy and mobile-shell polish remain outside this ticket.

## Final gate

Tests used OTP **29**, `MIX_TEST_PARTITION=rule-card`, `TMPDIR=/private/tmp/rule-card/`, PATH without Pi shims, and `--max-cases 4`. This checkout has no `.tool-versions`. Its isolated test database was created and migrated before the baseline.

| Gate | Result |
| --- | --- |
| Focused suites | **241 tests, 0 failures**, `evidence/final-focused.log:1` |
| Full suite before edits | **5 properties, 1822 tests, 27 failures**, `evidence/base-tests.log` |
| Final full suite | **5 properties, 1835 tests, 27 failures**, `evidence/final-tests.log` |
| Failure-name comparison with `comm -3` | Empty output; all 27 names match, `evidence/final-gate.log:4`, `base-failures.txt`, `final-failures.txt` |
| CoordinatorIntegration, PaneEnvironment, and CLITransport isolated from the full suite | **14 tests, 0 failures**, `evidence/flakes.log:1` |
| Compile with warnings as errors, format, whitespace | Exit 0 each, `evidence/final-gate.log:1` |
| Python tests | **24 tests, OK**, `evidence/python.log` |
| CSS tokens | Four tokens checked, zero findings, zero skipped dynamic tokens, `evidence/css-tokens.log` |
| `mix precommit --max-cases 4` | Existing `%{operator_path: 1}` hygiene failure, `evidence/final-precommit.log:1` |
| Same hygiene scan over pinned-base blobs | Same `%{operator_path: 1}`, `evidence/base-hygiene.log:1`; script retained alongside it |

The full suite is not all green. Existing Linux-only journal/command tests, sync-job tests, the renamed-window test, SessionsTest launch failures, and the inotify test still fail. The exact names match the baseline. Later precommit checks were run separately because hygiene stops the alias first.

## Cleanup

Preview PIDs **28398** and **96132** were stopped by PID after their runs. The initial failed preview processes exited themselves. Scratch pane PIDs **19865**, **19877**, and **26248**, and scratch tmux server PID **17498**, were stopped by PID. The earlier unauthenticated scratch Claude PID **17765** was also stopped by PID.

`evidence/cleanup.log` confirms the final processes are gone and port 4816 has no listener. Scratch databases and files remain for diagnosis. No live pane was captured or sent keys, no live board database was changed, and no user settings were edited.

## Round 2

The three card findings are fixed. The focused gate passes **281 tests**. The full suite has **27 failures**, all present in the newly merged baseline. No commit was made in this round.

### Merged baseline and snooze check

This round starts at **`2cc83530d27d3330a469e42e80a60c800f701035`**, the coordinator's merge of `feat/agent-reports` after the WIP commit. I ran `MIX_ENV=test mix ecto.migrate`, the affected suites, and the full suite before changing code.

The fresh baseline has **2102 tests, 5 properties, and 28 failures**. The comparison uses `evidence/r2-base-failures.txt`, not round 1's failure list. The initial affected suites passed 96 tests.

**Card snooze is not in this merged HEAD.** A source and migration search finds only Oban's configuration-job snooze, not a card snooze column, request state, or pending-and-not-snoozed reader. `AgentSessions.open_cards/1` still reads all pending requests. The existing hook/report/rule deduplication tests pass, but I cannot claim snoozed-card compatibility without that implementation. No unrelated snooze feature was added.

### Card changes and tests

| Finding | Change | Evidence |
| --- | --- | --- |
| The card did not show what the dialog asks | Facts now contain `dialog_lines`, at most 15 lines from the matched region. The question excerpt discards transcript above its dialog boundary. The card renders escaped plain text with the existing terminal styles. | `lib/foreman/session_waiting.ex:199`; `test/foreman/session_status_monitor_test.exs:113`, `:136`, `:185` |
| The heading and labels repeated the status | One heading says `<session name> waits at a permission dialog` or `<session name> asks a question in the terminal`. The required terminal-answer instruction follows the preview. | `lib/foreman_web/components/request_card.ex:102`; `test/foreman_web/live/needs_you_live_test.exs:34` |
| Rule cards offered note, Ask and Wrong question | A rule-only footer contains Focus terminal and Withdraw. Hook and report cards keep their existing footer and body. | `lib/foreman_web/components/open_card.ex:570`; `test/foreman_web/live/needs_you_live_test.exs:34`, `:114` |

The same card updates when a matching dialog changes, without writing on unchanged reads. Report adoption drops both `rule_id` and `dialog_lines` when it takes ownership.

Two related failures came from the new tests:

- The database had the new command, but the mounted LiveView kept the old preview. Its card-version key omitted `dialog_lines`. The key now includes them, and the test checks the already-open card after invalidation. See `lib/foreman_web/live/needs_you_live.ex:507` and `evidence/r2-red-refresh.log`.
- Removing the note box left Withdraw without its required reason, then the monitor recreated a withdrawn card on its next tick. Rule-card withdrawal now uses the internal reason `dismissed_from_card`. The same pane/process/rule/excerpt stays hidden until two reads confirm absence; a changed dialog can make a new card. This survives monitor restarts. Tests are at `test/foreman/session_status_monitor_test.exs:150` and `:167`.

Withdrawal still uses the Request machine. Absence still uses `SessionStatusConfirmation`. Its confirmed result is saved as `facts.rule_absence = "confirmed"` on the withdrawn card so it no longer suppresses a later prompt. There is no new lifecycle transition, migration, typing call, or shorter monitor interval. The project/name/row lock order is unchanged.

Failing-first evidence is in `evidence/r2-red-dialog.log`, `r2-red-ui.log`, `r2-red-withdraw.log`, `r2-red-dismiss.log`, and `r2-red-refresh.log`. The final focused run covers the fixes together.

### Round 2 screenshots

The Bash pane replayed **the real capture from round 1**, `evidence/real-permission.txt`. The monitor created the card from that pane and saved the dialog excerpt. Its visible command is `printf rule-card-proof > proof.txt`. The question pane replayed the saved real question fixture. This was a capture replay, not a new live Claude turn or a new timing claim.

I opened and inspected all **24 screenshots**. Each folder contains the permission card, question card, Sessions page, and permission session detail:

| Viewport | Light | Dark |
| --- | --- | --- |
| 1440x900 | `evidence/r2-ui-1440x900-light/` | `evidence/r2-ui-1440x900-dark/` |
| 820x1180 | `evidence/r2-ui-820x1180-light/` | `evidence/r2-ui-820x1180-dark/` |
| 390x844 | `evidence/r2-ui-390x844-light/` | `evidence/r2-ui-390x844-dark/` |

The files in each folder are:

- `01-needs_you_card_a7a5ce8b_bfa0_4e2e_acea_7.png`
- `02-needs_you_card_7376cb7f_86c7_4cff_9161_6.png`
- `03-sessions.png`
- `04-sessions_654d05d9_5072_4066_a572_0bf8b69.png`

All six verify runs report clean browser, LiveView, network, and layout checks. Existing contrast warnings remain. The heading wraps on mobile; the command is readable, and long terminal lines scroll within the preview. There is no note box, Ask, or Wrong question. Existing mobile navigation and the later ticket's session-detail panel remain unchanged.

The preview again used port 4816, `foreman_rule_card_preview`, stub agents, and only `rule-card-scratch`. No real board asks were made by the preview.

### Round 2 review and final gate

Reviewed Standards, then Spec, then Risk against the merged baseline and the working tree. No subagents ran. Details are in `evidence/r2-review-standards.md`, `r2-review-spec.md`, and `r2-review-risk.md`. The three requested Important findings, the stale-preview issue, and the unusable/immediately-recreated Withdraw issue are fixed. No Critical or Important finding remains for the card changes. Snooze compatibility remains unverified because the referenced code is absent.

The verification environment is unchanged: OTP 29, partition `rule-card`, `/private/tmp/rule-card/`, PATH without Pi shims, and `--max-cases 4`.

| Gate | Result |
| --- | --- |
| Merged baseline before edits | **2102 tests, 5 properties, 28 failures**, `evidence/r2-base-tests.log` |
| Final focused suites | **281 tests, 0 failures**, `evidence/r2-final-focused.log` |
| Final full suite | **2109 tests, 5 properties, 27 failures**, `evidence/r2-final-tests.log` |
| `comm -13` on sorted failure names | No added failure, `evidence/r2-final-gate.log:5` |
| Baseline-only failure | PaneEnvironmentTest; it also failed alone before edits, `evidence/r2-base-pane.log` |
| Final isolated reruns | CoordinatorIntegration: 2 passed; PaneEnvironment: 1 passed; CLITransport: 14 passed. Logs are `evidence/r2-final-<suite>.log` |
| Compile, format, whitespace | Exit 0 for each, `evidence/r2-final-gate.log:1` |
| CSS tokens | 13 checked, no findings, no skipped dynamic tokens, `evidence/r2-css-tokens.log` |
| Python tests | 24 passed, `evidence/r2-python.log` |
| `mix precommit` | Same existing `%{operator_path: 1}` hygiene failure, `evidence/r2-precommit.log` |
| Hygiene against merged-base blobs | Same finding, `evidence/r2-base-hygiene.log`; the reproducible script is beside it |

The full suite is not all green. Its 27 remaining failures are the same platform/environment failures described in round 1. This round makes no claim to fix them.

### Correction check and cleanup

I treated the generic note controls as unrelated to answering a prompt. That missed the explicit Focus-only card requirement. The new LiveView tests reject that exact layout while requiring hook/report controls to remain.

Proposed lesson record for the coordinator, since builders must not allocate tickets:

```text
check: LiveView regression, test/foreman_web/live/needs_you_live_test.exs
blocks: a source=rule card with card-text, card-ask or card-wrong-question controls
passes: hook and report cards with those original controls
build state: built and passing in this round
```

No lesson ticket was created. The check is already in the owned test suite.

Preview PID **93282**, replay pane PIDs **93278** and **93281**, and scratch tmux server PID **93125** were stopped by PID. `evidence/r2-cleanup.log` confirms they are gone and port 4816 has no listener. No live database, live pane, user config, commit, or ticket was changed.

## Try it

**The preview is running from clean HEAD `04ac76a3dde68d272dcc975c21e51fabaff90532` and is intentionally left running for Ryan.** The coordinator committed step 2 and merged main again. This refresh made no code changes. The previous preview server (31668) was stopped; the scratch tmux server and both Claude sessions were preserved.

### Snooze integration

A snoozed rule card remains pending and counts as an open card for its session. It leaves active Needs you until its time, unless the dialog clears first. Two absent reads supersede the card and end its snooze without a wake record or a claimable “Back from snooze” notification. The merged lifecycle already did this correctly; no lifecycle or query change was needed.

New monitor tests cover both permission and question cards, one-card deduplication while snoozed, silent closure after two absent reads, and timed return of the same card when the dialog remains. These tests passed against the merged behavior; they are regression coverage, not evidence of a lifecycle bug fixed here.

The UI did need a change. Snooze now appears in the rule-card footer beside Focus terminal and Withdraw, rather than in the header. The LiveView test failed first on the footer selector (`evidence/r3-red-ui.log`), then passed with snooze/Undo interactions for both card types. Hook/report placement is unchanged.

The first browser recording exposed a second issue: a downward-opening footer menu was clipped by the card. The rule-card menu now opens upward; other menus retain the original placement. The final walkthrough successfully clicks the preset. A 390px browser hit-test also passes, with the open menu in `evidence/r3-mobile-menu.png`.

Step 2 files (now committed by the coordinator):

- `lib/foreman_web/components/open_card.ex`
- `lib/foreman_web/components/snooze_ui.ex`
- `lib/foreman_web/live/needs_you_live.ex`
- `test/foreman/session_status_monitor_test.exs`
- `test/foreman_web/live/needs_you_live_test.exs`

### Checks on the merged tree

Latest refresh at **`04ac76a3dde68d272dcc975c21e51fabaff90532`**:

- Preview and test migrations both passed, applying `20261203191206 ExtendMessageQueue`. Logs: `evidence/r4-preview-migrate.log`, `evidence/r4-test-migrate.log`.
- Focused suites: **234 tests, 0 failures**, including the formerly failing snooze CLI-wait test. Log: `evidence/r4-focused.log`. This uses the same nine suites as the prior final focused run.
- Rebuilt preview assets successfully (`evidence/r4-assets.log`). Restarted with the same environment and `TRY_IT_KEEP_DATA=1`, preserving both card and session IDs.
- All six walkthrough steps pass on this HEAD, including both dialogs and both Waiting on you badges. Neither card is left snoozed. No code changes were needed; the worktree remains clean.
- The full suite and screenshot matrix were not rerun for this refresh. Results below are historical checks from the prior merge, not claims about the latest HEAD.

Previous checks at `171fae89644c0940db3cedde2a14e50bb31d5353`:

- Ran `MIX_ENV=test mix ecto.migrate` before edits: `evidence/r3-migrate.log`.
- Initial focused suites: **221 tests, 1 failure**, the known `Foreman.SnoozesTest` CLI-wait test (`evidence/r3-base-focused.log`).
- Final focused suites, including card snooze LiveViews: **234 tests, 1 failure**, the same known CLI-wait test (`evidence/r3-final-focused.log`).
- Monitor, Needs you, and card-snooze LiveViews together: **76 tests, 0 failures** (`evidence/r3-green.log`).
- Final full suite: **2179 tests, 5 properties, 28 failures** (`evidence/r3-full.log`). Its failure names are round 2's 27 plus the known CLI-wait failure. This is a comparison with round 2, not a fresh full-suite baseline at the merge; see `evidence/r3-failure-comparison.txt`.
- Compile with warnings as errors, formatting, and whitespace pass (`evidence/r3-final-gate.log`). CSS-token check has no findings (`evidence/r3-css-tokens.log`).
- `mix precommit --max-cases 4` still stops at the existing `%{operator_path: 1}` hygiene finding (`evidence/r3-precommit.log`). The known CLI failure and hygiene finding were not changed.
- Twelve card screenshots cover 1440x900, 820x1180, and 390x844 in actual light/dark themes. All were inspected; browser, LiveView, and layout checks are clean. Folders: `evidence/r3-ui-<size>-<theme>/`. At 390px, Withdraw wraps onto a second row without overlap. Dark captures use the app's `phx:theme` local-storage key, not verify's ReportSystem theme names.

Reviewed the small diff for Standards, Spec, then Risk: no lifecycle change, no additional terminal typing path, and no change to non-rule menu placement. The remaining known test failures are reported above, not treated as passing.

### Running preview and processes

URL: **http://localhost:4816/needs-you**

| Process | PID | State |
| --- | --- | --- |
| Phoenix/BEAM preview | **90918** | Listening on 127.0.0.1:4816 |
| Scratch tmux server | **30476** | Socket `rule-card-scratch`, session `rule-card` |
| Real Claude Code, permission | **30629** | Window `permission`, pane `%0`, Bash permission dialog |
| Real Claude Code, question | **30641** | Window `question`, pane `%1`, question with Blue/Green options |
| Erlang child setup | 90947 | Child of preview |
| Development file listener | 90986 | Child of Erlang setup |
| DNS helpers | 91110, 91111 | Preview helper processes |

Current process evidence: `evidence/r4-process-tree.txt`. The HTTP probe returned 200. The preview log has no error after the latest restart.

The preview runs from this worktree with `PORT=4816`, database **`foreman_rule_card_preview`**, scratch config directory **`/private/tmp/rule-card/config`**, both `FOREMAN_PLANNING_TMUX_SOCKET` and `FOREMAN_EXTERNAL_TMUX_SOCKET` set to **`rule-card-scratch`**, and **`FOREMAN_SESSION=try-it-fm-w7e.3`**. Launcher: `/private/tmp/rule-card/try-it-preview.exs`; log: `/private/tmp/rule-card/try-it-preview.log`; PID file: `/private/tmp/rule-card/try-it-preview.pid`. It starts the real session monitor and snooze scheduler but leaves external job execution disabled.

These are **real Claude Code 2.1.335 processes**, not capture replays. Both are paused awaiting an answer, with no model generation running while they wait. Creating the dialogs used short turns; neither dialog has been answered. Claude uses the isolated scratch configuration with user hooks and MCP configuration excluded. Final pane captures are `evidence/r3-real-permission.txt` and `evidence/r3-real-question.txt`.

| Session | Project/ticket | Card |
| --- | --- | --- |
| Manual Claude (`75f0a62d-4811-48df-b6cd-f9a2a8151c1f`) | `sample / s-1` | `d47d1acb-bca4-4943-89ae-7987fd91fd55` |
| Design question (`68af8e12-5714-4ee7-91bf-516084c01d1c`) | `sample / s-2` | `042167e9-e617-4693-a734-d78085057b87` |

Both cards are pending and neither is left snoozed. Both sessions show **Waiting on you** (`evidence/r4-preview-state.txt` and the new recording). To inspect the scratch terminals directly: `tmux -L rule-card-scratch attach -t rule-card`. Answering a dialog resumes that Claude turn; the walkthrough deliberately does not answer either.

### Walkthrough

Path: `/Users/ryanmessner/dev/foreman/builds/fm-w7e.3/walkthrough.json`

Six steps open Needs you, check the permission heading/command/Focus terminal button, snooze and wake that card, inspect the question and its options, then check both session badges. The final step collapses the narration so it does not cover the badges.

```bash
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs check \
  /Users/ryanmessner/dev/foreman/builds/fm-w7e.3/walkthrough.json

node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-w7e.3/walkthrough.json \
  --url http://localhost:4816 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-w7e.3/evidence/try-it-2
```

Result on **04ac76a**: **valid six-step walkthrough; recording exit 0**, all checks passed (`evidence/r4-walkthrough-check.log`, `evidence/r4-record.log`). Inspected frames from the new recording showing both dialogs and the unobscured Waiting on you badges.

**Use this new video of the committed HEAD**, not the earlier recordings:

`/Users/ryanmessner/dev/foreman/builds/fm-w7e.3/evidence/try-it-2/page@62025d1248d3d02ad6da97b000c01745.webm`

### Stop after Ryan finishes

Check the PIDs still identify these processes before stopping them:

```bash
ps -p 90918,30629,30641,30476 -o pid,ppid,command
kill 90918
kill 30629 30641
kill 30476
lsof -nP -iTCP:4816 -sTCP:LISTEN
```

The preview's helper children should exit with BEAM; if any remain, verify their identities against `evidence/r4-process-tree.txt` before stopping them by PID. Do not kill the default tmux server. The scratch database and files can remain for diagnosis. No commit was made in this round.

