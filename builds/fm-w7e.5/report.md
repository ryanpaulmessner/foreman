# fm-w7e.5 report

Implemented in `feat/agent-reports`, against `467565e25d5802466a1e42e2c522888c6fcf90cc`. No commits, pushes, ticket edits, CLI installation, or live-board changes.

The focused gate passes **226 tests**. The full suite has **27 failures**, all present in the baseline. `mix precommit` stops at the baseline's existing hygiene finding. The implementation is ready for coordinator review, not an all-green repository claim.

## What changed

- `lib/foreman/session_report.ex` validates reports and applies their counters, lifecycle events, and cards in one transaction.
- `lib/foreman/cli.ex:567` parses the new command. `lib/foreman/agent_commands.ex:107` handles it without ticket-prefix resolution.
- `lib/foreman/session_waiting.ex:127` reuses existing session-waiting cards, creates missing ones, and closes them after working or idle reports. Name and UUID lookup share the same card identity.
- `SessionStatus` now uses screen and activity change times for report freshness. Title changes alone do not invalidate a report. Observer history includes the report receipt time as well as its counter, so a restarted agent can reuse a counter.
- Report-owned cards survive screen redraws. They close when a report yields to a non-waiting observation or its session ends. External actions target the registered pane rather than the active pane of its window.
- One migration adds nullable `report_started_at`. The lifecycle machine and its generated docs are unchanged.
- `docs/sessions/bb-cli.md:72` documents the command and restart contract for the extension ticket.

## Command and stored interface

```sh
foreman session report --state working --seq 41
foreman session report --state waiting --kind permission --seq 42
foreman session report --state idle --seq 43
```

`--state` accepts `working`, `idle`, or `waiting`. Waiting requires `--kind question|permission|usage_limit`; the other states reject it. `--seq` is required, from 0 through 9223372036854775807. `FOREMAN_SESSION` supplies the registered name, and `--session` overrides it. `--json` retains the existing CLI result format.

The API action is `session_report`. It accepts `session`, `state`, `kind`, `seq`, and optional `started_at`. Success returns `id` and the stored lifecycle `state`. An ignored report also returns `ignored: true`. Unknown or ended names return HTTP 422 with `unknown_session` and a clear message. Invalid reports return 422. The CLI retains exit 0 with a warning for handled failures. The command is transient and never enters the spool.

Tests: `test/foreman/session_report_cli_test.exs:5`, `:41`; `test/foreman/cli_transport_test.exs:28`, `:61`; `test/foreman/session_report_test.exs:48`, `:291`.

| Stored field | Value |
| --- | --- |
| `report_state` | `working`, `idle`, `waiting.question`, `waiting.permission`, or `waiting.usage_limit` |
| `report_seq` | Last accepted counter, bigint |
| `report_at` | Board receipt time, UTC with microseconds |
| `report_started_at` | Optional agent process start time, UTC with microseconds |
| `status_signal` | `report` on acceptance |
| `status_rule` | Null on acceptance |

Storage evidence: `test/foreman/session_report_test.exs:320`. The new nullable column has no backfill and passes an up/down round trip at `test/foreman/session_report_migration_test.exs:11`.

### Counter resets

An agent that resets its counter sends `--started-at <UTC-ISO8601>` on every report. It chooses this timestamp once at process start and keeps it unchanged for that run. A later start time allows a counter reset. Older start times are ignored even with larger counters. Within one start time, lower and equal counters are ignored without changing the session row or card.

Without `--started-at`, the counter must increase for the row's lifetime. Once a timestamped report is accepted, reports without a start time are ignored. Future timestamps are refused. JavaScript millisecond timestamps are accepted and normalized for Ecto's microsecond column.

Tests: `test/foreman/session_report_test.exs:37`, `:82`, `:145`, `:307`; CLI flag validation at `test/foreman/session_report_cli_test.exs:21`.

## Events and cards

All status changes use existing lifecycle events through `AgentSessions.fire`. Card creation and closure also use the existing Request machine. Repeated reports of the same state preserve `state_at`.

| Report | Existing events |
| --- | --- |
| working | `output_changed` |
| idle | `output_changed` if needed to leave starting or a usage wait, then `quiet`; no two-read delay |
| waiting, permission | `permission_prompt` |
| waiting, question | `asked` |
| waiting, usage_limit | `usage_limit` |
| Leaving a permission wait | `prompt_cleared` before the target event |
| Leaving a question wait | `last_card_closed` before the target event |
| Leaving a usage wait | `output_changed` before the target event |

An already-matching lifecycle state needs no transition. Tests cover all waiting kinds and working clearance at `test/foreman/session_report_test.exs:63`, idle at `:320`, and unchanged state time at `:119`.

Waiting maps to the existing card reasons: permission to `permission`, question to `input`, and usage limit to `usage_limit`. A matching pending session-waiting card is reused. A different reason replaces the old session-waiting card. A later working or idle report closes these cards, not unrelated approvals. Sessions without a project and ticket still change status but open no card.

The report takes repository and session-name locks before checking its counter and changing cards. Failed card creation rolls back the report and the command receipt transaction. A coordinator's usage report belongs to that coordinator, not its child build.

Tests: `test/foreman/session_report_test.exs:63`, `:95`, `:177`, `:254`, `:264`, `:276`.

A waiting report captures the external target's pane, process, and screen fingerprint for existing card actions. Capture failure does not lose the status report, but Continue refuses without that evidence. Continue also refuses a replaced process or ended session. Tests: `test/foreman/session_report_test.exs:161`, `:200`, `:213`.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| A pane build reaches its own registered row | Real CLI-to-endpoint path using `FOREMAN_SESSION`, `test/foreman/cli_transport_test.exs:28`; parent row remains unchanged, `test/foreman/session_report_test.exs:320` |
| Lower and equal counters are ignored | `test/foreman/session_report_test.exs:37` asserts the complete session row is unchanged |
| Waiting opens one card; working closes it and shows Working | Three waiting-kind cases at `test/foreman/session_report_test.exs:63`; existing ask reuse at `:177` |
| Idle applies immediately | `test/foreman/session_report_test.exs:320`, without any monitor tick |
| Board down returns fast and writes nothing to spool | `test/foreman/cli_transport_test.exs:61`, bounded under 3 seconds with unchanged spool count |
| Help lists the command if a help table exists | This base has no command-help table or `help session` implementation. The conditional requirement does not apply. The command is documented in `docs/sessions/bb-cli.md:72`. |

Additional required evidence:

- A stored report wins, yields after two conflicts, and a new counter wins again: `test/foreman/session_report_test.exs:127`.
- A new start can reuse a yielded counter: `test/foreman/session_report_test.exs:145`.
- Title-only changes do not stale reports; screen changes do: `test/foreman/session_status_test.exs:147`, `:159`.
- A capture cannot overwrite a newer report: existing regression `test/foreman/session_status_monitor_test.exs:245`, included in the focused gate.
- No new lifecycle transitions: `git diff` has no change to `lib/foreman/session_lifecycle.ex`; its suite is in the focused gate.

## Sequential self-review

Reviewed Standards, then Spec, then Risk against the pinned base and all uncommitted files. No subagents ran.

- Standards found two minor issues: repeated target construction and a missing public return-contract doc. Both are fixed. No Critical or Important finding remains. See `evidence/review-standards.md`.
- Spec found Important issues in name-versus-UUID card lookup and missing restart documentation. Both are fixed and tested. See `evidence/review-spec.md`.
- Risk found Important issues in Continue's process check, nested rollback followed by receipt insertion, and millisecond timestamp storage. Each had a failing executable check and now passes. See `evidence/review-risk.md`.

The reviews set aside the Pi extension, rule-created cards without reports, browser checks, and the epic's human timing audit because the brief excludes them. No new ticket is requested.

## Final gates

Environment: OTP 29; this checkout has no `.tool-versions`. Tests used `MIX_TEST_PARTITION=agent-reports`, `TMPDIR=/private/tmp/agent-reports/`, PATH without Pi shims, and `--max-cases 4`. The isolated test database was created and migrated before the baseline run.

| Gate | Result |
| --- | --- |
| Focused report, CLI transport, status, monitor, migrations, waiting cards, lifecycle, identity, requests, and request API | 226 tests, 0 failures, `evidence/touched.log:12` |
| Full baseline before edits | 5 properties, 1794 tests, 28 failures, `evidence/base.log:466` |
| Final full suite, same seed as baseline | 5 properties, 1822 tests, 27 failures, `evidence/final.log:442` |
| Failure-name comparison with `comm` | No new failures. The baseline-only DocCheckEscriptTest failure passes in the final suite. `evidence/comparison.log:1` |
| CoordinatorIntegrationTest alone | 2 tests, 0 failures, `evidence/coordinator-retry.log:6` |
| PaneEnvironmentTest alone | 1 test, 0 failures, `evidence/pane-retry.log:5` |
| CLITransportTest alone | 11 tests, 0 failures, `evidence/cli-retry.log:6` |
| Compile with warnings as errors, formatter, whitespace | Exit 0 for each, `evidence/final-gate.log` |
| Python tests | 24 tests, OK, `evidence/python.log` |
| `mix precommit --max-cases 4` | Stops at `%{operator_path: 1}`, `evidence/precommit.log:1` |
| Same hygiene scan over pinned-base blobs | `%{operator_path: 1}`, `evidence/base-hygiene.log:1`; reproducible script in `evidence/base_hygiene.exs` |

The precommit failure is unchanged, not fixed. Its later checks were run separately. The final full-suite failures are the baseline platform and environment failures listed in `evidence/final-failures.txt`. An intermediate full run hit the known PaneEnvironmentTest flake; the final same-seed run and latest isolated retry pass it.

Failing-first evidence includes `red-cli.log`, `red-validation.log`, `red-board.log`, `red-counter.log`, `red-cards.log`, `red-restart.log`, `red-screen-fresh.log`, `red-yield.log`, `red-restart-history.log`, `red-pane-target.log`, `red-card-end.log`, `red-continue.log`, `red-review.log`, `red-rollback.log`, and `timestamp.log`, all under `evidence/`. The final focused gate checks their fixes together.

## Handoff

No preview or agent-owned long-running process was started. No live pane was captured or sent keys by a manual check. Tests used their isolated fixtures and fake tmux runners. No live board restart, production database change, user-settings edit, CLI installation, commit, or ticket closure occurred.

Not verified here: a real Pi extension sending reports. That implementation belongs to the skills-repo ticket. Its caller must send a stable `--started-at` value if it resets counters across restarts.
