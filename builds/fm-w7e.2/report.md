# fm-w7e.2 — stopped for signal redesign

**Not ready for integration or deployment.** Ryan answered decision `d9785988-8b63-4ab0-92dd-78454a4b74cf` with **Stop for signal redesign** on 2026-12-03. The implementation and tests remain uncommitted on `feat/status-monitor`, based on `7babea9cee3ad9f00543731031a976beae6b9001`. No tickets were created or closed.

## Blocking finding

Two real Claude Code 2.1.335 turns on the isolated worktree board stayed **Idle while Claude worked**. The pane title remained `✳ …`, both with a detached pane and with an attached tmux client. The installed Claude formatter uses the busy mark only when the terminal is not multiplexed. The approved decision function therefore cannot distinguish working from idle on this version in tmux.

Evidence and reproduction: `evidence/title-contract-blocker.md:1`, `evidence/real-claude-latency.log:1`, `evidence/real-claude-attached.log:1`, and `evidence/real-claude-latency.py:1`. Claude completed the requested essays; this was not an authentication failure. No signal workaround or user-settings change was made.

**Next:** the coordinator must revise the signal contract, then rerun the real-Claude acceptance. The ticket is not done; no DONE marker is emitted.

## Implemented, but held

- Both tmux listings carry title and current command. The board listing also supplies the pane id and is reused within a tick.
- `SessionMonitor` owns history between `Sessions.reconcile/2` calls. `SessionStatusObserver` calls `SessionStatus.decide/1`, caches screens, and uses the declared `SessionStatusConfirmation` machine for two-read checks. Ended/replaced sessions lose their cache entries.
- `AgentSessions.observe_status/5` applies existing lifecycle events and saves state/evidence in one update. Stable status and evidence cause no update. The capture-to-commit guard rejects observations superseded by a new pane registration or report.
- External-card tmux errors now preserve the card. Existing card reconciliation runs before current status observation so closing an old digest-based card cannot overwrite the new prompt-rule result.
- A reversible migration adds five nullable columns, without backfill. The lifecycle machine and its generated document are unchanged.
- The detail page hides output age for title, rule, and report evidence. Activity/null evidence retains the existing output-age text. No new evidence-line design or rule-made card was added.

### Stored interface

`lib/foreman/agent_session.ex:35` defines:

| Field | Database type | Meaning |
|---|---|---|
| `report_state` | text | `working`, `idle`, `waiting.permission`, `waiting.question`, or `waiting.usage_limit` |
| `report_seq` | bigint | Last accepted report counter; ingestion belongs to fm-w7e.5 |
| `report_at` | timestamp, microseconds | Report time |
| `status_signal` | text | `report`, `title`, `rule`, or `activity` |
| `status_rule` | text | Matched rule id, otherwise null |

All five are nullable. There is no report endpoint or CLI command. The observer converts the stored waiting suffix to the decision function's kind. Contract notes are in `docs/session-status-decision.md`.

### Events from decisions

Implemented at `lib/foreman/session_status_observer.ex:74` and applied through the unchanged lifecycle at `lib/foreman/agent_sessions.ex:469`:

| Decision | Existing events |
|---|---|
| Working | `output_changed` |
| Idle, confirmed twice | `quiet`; an initially starting row first receives `output_changed` so the existing machine can reach idle |
| Activity fallback idle | `quiet` at the existing 120-second threshold |
| Permission wait | `permission_prompt` |
| Question wait | `asked` |
| Usage-limit report | `usage_limit` |
| Permission absent twice | `prompt_cleared`, then the current decision's event |
| Question absent twice | `last_card_closed`, then the current decision's event |

Report-conflict and prompt-absence confirmation advance together, not serially. A report yields after two conflicting reads, and stays rejected until a new counter. Working/waiting decisions otherwise apply on the first read. No cards are created by these observations.

## Acceptance evidence

| Ticket requirement | Evidence |
|---|---|
| Spinner → idle fires quiet on the second read | `test/foreman/session_status_monitor_test.exs:45` |
| Permission/question rules wait without a card and clear after two reads | `test/foreman/session_status_monitor_test.exs:60` |
| Ten working sessions × 100 ticks: zero session updates | SQL telemetry count at `test/foreman/session_status_monitor_test.exs:75` |
| Capture only when needed | `test/foreman/session_status_monitor_test.exs:134`; title-cycle cache invalidation at line 122 |
| Non-Claude/Pi program retains 120-second activity behavior | `test/foreman/session_status_monitor_test.exs:166` |
| Lifecycle tests pass unchanged | Included in the 221-test passing run, `evidence/touched.log:1`; no lifecycle source/doc diff |
| Real Claude idle within 10 seconds and working within 5 seconds | **Failed.** Title does not expose working in current Claude/tmux. Stop decision above |
| Both listings include title and command; board listings are shared | `test/foreman/session_status_monitor_test.exs:349` and line 249 |
| Tmux errors change nothing; missing pane ends | `test/foreman/session_status_monitor_test.exs:146`, 315, 336, 344, and 115 |
| Reversible nullable migration, no backfill | `test/foreman/session_status_migration_test.exs:11` |
| Output age follows evidence source | Five LiveView cases at `test/foreman_web/live/session_live_test.exs:104` |
| Stored report precedence and two-read conflict | `test/foreman/session_status_monitor_test.exs:226` and 178 |
| Capture cannot overwrite a newer report | `test/foreman/session_status_monitor_test.exs:201` |

Failing-first logs are saved for listings, migration, idle, prompt rules, board sessions, reports, cache invalidation, UI, external-card errors, review fixes, and malformed board listings. They use `red-*.log` filenames in `evidence/`. Passing results are in the matching green logs or the final touched-suite run.

## Browser evidence

Preview: port 4812, scratch database `foreman_status_monitor_preview`, private config under `/private/tmp/status-monitor`, both tmux sockets `status-monitor-scratch`. Stub `claude` and `pi` preceded the normal PATH for the preview. The separate real-Claude probe used the installed executable explicitly and an isolated Claude config.

Seeded states: title working, permission rule, question rule, title idle, activity fallback. After screenshots used live scratch panes; the before screenshots used seeded rows. All requested screenshots were inspected, including dark mode set with `--local-storage phx:theme=dark`. The initial matrix tool's nominal dark rows did not change this app's theme, so explicit dark runs replaced that evidence.

Each folder below contains the Sessions page and the same session-detail page, plus `result.json` and `summary.md`:

| Phase/theme | 1440×900 | 820×1180 | 390×844 extra check |
|---|---|---|---|
| Before light | `evidence/before-light-matrix/01-*.png`, `02-*.png` | same folder, `05-*.png`, `06-*.png` | same folder, `09-*.png`, `10-*.png` |
| Before dark | `evidence/before-dark-1440/` | `evidence/before-dark-820/` | `evidence/before-dark-390/` |
| After light | `evidence/after-light-1440/` | `evidence/after-light-820/` | `evidence/after-light-390/` |
| After dark | `evidence/after-dark-1440/` | `evidence/after-dark-820/` | `evidence/after-dark-390/` |

All final screenshot runs report clean: zero console errors, page errors, failed requests, or LiveView disconnects. The detail-page output age is gone for title evidence. Existing mobile tree truncation and the no-card question's “Answer on the card” copy remain; the latter belongs to the later card/UI work, not this ticket.

## Sequential self-review

Axes ran against the supplied base, including new and uncommitted files. No subagents.

- **Standards:** no Critical/Important implementation findings. Minor: the observer repeats the shell-name list for capture eligibility. Confirmation is declared on `Foreman.Fsm`; lifecycle states are never assigned outside `SessionLifecycle.step`. See `evidence/review-standards.md`.
- **Spec:** fixed Important error/card ordering and serial-confirmation findings, with red/green regressions. **Critical remains open:** the approved title contract fails on real Claude 2.1.335 in tmux. Ryan ordered a stop for redesign. See `evidence/review-spec.md`.
- **Risk:** fixed an Important capture/report race by checking the observed registration and report identity under the row lock. Added malformed-board-listing protection to avoid ending sessions on an unreadable listing. Migration round-trip and zero-update tests passed. See `evidence/review-risk.md`.

Declined to judge: rule-made cards, report ingestion/counter rejection, complete status-line evidence UI, and other programs' status redesign. These remain later-ticket work or explicit non-goals.

**Deadlock path:** this change replaces the monitor's use of `AgentSessions.observe_output` with `observe_status`. It keeps the existing session-name advisory lock → session-row lock order, and the board path's outer project/planning locks. It removes per-output session updates. It does **not** claim to fix the existing 40P01 deadlocks.

## Verification at stop

Environment: OTP 29; no `.tool-versions` in this checkout. Tests used `MIX_TEST_PARTITION=status-monitor`, `TMPDIR=/private/tmp/status-monitor/`, PATH without Pi shims, and `--max-cases 4`. The isolated test database was created and migrated before the baseline.

| Gate | Result |
|---|---|
| Focused monitor/migration/lifecycle/context/identity/status/LiveView suites | **221 tests, 0 failures**, `evidence/touched.log:1` |
| Compile with warnings as errors | Exit 0, `evidence/compile.log` |
| Format and diff whitespace | Exit 0, `evidence/format.log`, `evidence/diff-check.log` |
| Python precommit tests | **24 tests, OK**, `evidence/python-tests.log:1` |
| Baseline full suite | **5 properties, 1751 tests, 27 failures**, `evidence/baseline-tests.log` |
| Final full suite | **5 properties, 1774 tests, 28 failures**, `evidence/final-tests.log:469` |
| CLITransportTest isolated retry | **9 tests, 0 failures**, after an earlier full-run flake |
| PaneEnvironmentTest isolated retry | **1 failure**, `evidence/pane-environment-retry.log:1`; not cleared |
| `mix precommit --max-cases 4` | Stops at existing hygiene failure `%{operator_path: 1}` |
| Real-Claude acceptance | Failed; user ordered stop |

`comm` results are in `evidence/comparison.log`. The final full run adds the known-flaky PaneEnvironmentTest name relative to this baseline; its isolated retry also failed, so **the full-suite equality gate is not claimed passed**. Excluding the three brief-named flaky suites gives equal failure names. The existing SessionsTest and renamed-window SessionTmuxTest failures are unchanged from the base. The coordinator should rerun the pane-environment check during resumed work.

The pinned base's tracked contents produce the same hygiene failure using the unchanged checker; normalized base/final hygiene diagnostics compare equal with `comm`. Compilation, formatting, Python tests, and the Elixir suite were run separately because hygiene stops the precommit alias.

## Cleanup and remaining work

Preview PID 35900, monitor PID 44031, and PTY helper PID 88117 are stopped. The helper required SIGKILL by PID after its normal termination waited on the tmux client. The private tmux server is stopped and port 4812 has no listener; see `evidence/cleanup.log`. The earlier monitor PID 19242 was also stopped by PID. No default/live tmux session was modified, no live board database was used, and no board restart, commit, push, merge, or CLI installation occurred.

Scratch databases and `/private/tmp/status-monitor` remain for diagnosis. The copied credential file was removed. A broader scratch-config deletion was refused by the command guard and was not retried through another mechanism.

Remaining work, in order:

1. Coordinator redesigns the incompatible Claude title contract and obtains any needed approval.
2. Apply the approved contract, retain the passing integration tests, and add real-version regression evidence.
3. Prove real-Claude Working/Idle latency on the isolated board.
4. Resolve or baseline-confirm the PaneEnvironmentTest retry failure, then rerun the full comparison and review gates.
5. Review for integration only after those blockers clear. Do not treat this build as complete.

Board delivery note: the final progress event was accepted, but `foreman report` was refused because forge events had moved the board overlay to `merged` for PR 39 while this build was waiting/closing out. Read-only `foreman show fm-w7e.2 --overlay --json` confirmed those observed events. I made no stage repair or retry. This worktree still has the uncommitted implementation on the supplied base; the coordinator must reconcile the overlay separately. The report file above is the handoff artifact.
