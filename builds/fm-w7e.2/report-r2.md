# fm-w7e.2 round 2

Ready for coordinator review. No commit, push, merge, deployment, ticket creation, or ticket closure was made.

The screen contract now works on real Claude Code 2.1.335 in scratch tmux. The focused gate passes 222 tests. The full suite retains the baseline failures and the known PaneEnvironmentTest flake. That test fails alone on both the pinned base and the final tree; earlier isolated final-tree runs also passed. `mix precommit` stops at the same baseline hygiene finding.

## Round-2 changes

- `SessionStatus.decide/1` no longer treats `✳` as idle. A prompt box without a working or waiting rule gives `screen` evidence. Missing boxes fall back to activity.
- Two data rules give Working: `working` reads the interrupt footer; `working_spinner` reads a spinner timer above the box. The timer accepts narrow terminals without token counts.
- Prompt-box detection stays in `SessionStatusRules`; it does not depend on main's `PromptBox` module. It finds the last two plain rule lines in the bottom 12 non-empty lines, with `❯` on the first row between them. Suggestion text is allowed.
- The observer captures when the activity mark changes, the previous decision was working, or confirmation is pending. Confirmed idle and waiting reuse the screen while the mark is unchanged. Two-read idle and prompt-clear confirmation remain on `SessionStatusConfirmation`.
- Real manual-mode Bash prompts have an optional `ctrl+x r to report unwanted prompt` footer. The saved-screen test exposed that mismatch; the Bash rule now accepts it.
- Updated the decision documentation, approved spec revision, design-pack revision note, and offline explain signal order. No new page copy or evidence-line UI was added.

Nine new real screens and their titles/version metadata cover streaming output, a tool run, timer-only working, ordinary idle, grey suggestions, a background agent, a background clock shell, quoted interrupt text, and the permission-footer variant. See `test/fixtures/session_status/README.md:40` and `manifest.json:10`.

The subagent request backgrounded itself and ended the foreground turn. Its saved screen is correctly idle under the approved contract, rather than being presented as a foreground-working sample. The separate long foreground tool turn proves sustained Working.

## Whole-ticket acceptance evidence

Paths in this table are relative to the worktree unless they start with `evidence/`, which is beside this report. Round 1's implementation remains in WIP commit `d0cffe5`; its original evidence is retained in `report.md` and `evidence/`.

| Acceptance or required behavior | Evidence |
|---|---|
| Working to idle fires `quiet` on the second read | `test/foreman/session_status_monitor_test.exs:47` |
| Permission and question rules wait without a card, then clear after two reads | `test/foreman/session_status_monitor_test.exs:62` |
| Ten working sessions over 100 ticks cause zero session-row updates | SQL telemetry assertion in `test/foreman/session_status_monitor_test.exs:77`; now uses the real working screen rule, not a spinner title |
| Approved capture rule | `test/foreman/session_status_monitor_test.exs:144` and `:161` |
| Non-Claude programs retain the 120-second activity rule | `test/foreman/session_status_monitor_test.exs:210`; decision boundaries at `test/foreman/session_status_test.exs:235` |
| Lifecycle machine unchanged and passing | `lib/foreman/session_lifecycle.ex` has no diff from the base; its tests are included in `evidence/r2-touched.log:1` |
| Real Claude Working within 5 seconds and Idle within 10 seconds | `evidence/real-claude-latency-r2.log:1`, with replay script `real-claude-latency-r2.py:1` |
| Both listings carry title and current command | `test/foreman/session_status_monitor_test.exs:393`; board listing reuse at `:293` |
| Tmux errors preserve status and confirmation; a missing pane ends | `test/foreman/session_status_monitor_test.exs:190`, `:359`, `:380`, `:388`, and `:125` |
| Five nullable columns, reversible, no backfill | `test/foreman/session_status_migration_test.exs:11` |
| Output age is hidden for non-activity evidence, including `screen` | `test/foreman_web/live/session_live_test.exs:103` |
| Reports retain precedence and yield after two conflicting reads | `test/foreman/session_status_test.exs:113`; monitor tests at `:222` and `:270` |
| A capture cannot overwrite a newer report | `test/foreman/session_status_monitor_test.exs:245` |
| Star title alone does not mean idle | `test/foreman/session_status_test.exs:183` |
| Real working rules have positive and negative screens | Manifest tests at `test/foreman/session_status_rules_test.exs:10` and `:28`; timer-only regression at `:40` |
| Background output and quoted interrupt text do not hold Working | `test/foreman/session_status_test.exs:23`, `test/foreman/session_status_monitor_test.exs:177`, and `evidence/real-claude-background-r2.log:1` |
| Explain reports the revised signal names and order | `test/foreman/session_explain_cli_test.exs:79`; `lib/foreman/session_explain_cli.ex:36` |

The ticket's old “no capture for a spinner title” and title-change idle wording are superseded by the approved round-2 brief. Command counts are now **1,100 over 100 ticks** for ten working external sessions: 100 pane listings and 1,000 captures, with zero session updates. Two board sessions over two unconfirmed-idle ticks make two external listings, two board listings, and four captures. Confirmed unchanged idle or waiting adds no capture.

## Real-Claude checks

The worktree board used port 4812, database `foreman_status_monitor_preview`, a scratch Foreman config, and `status-monitor-scratch` for both sockets. Claude used a separate config and the existing `/private/tmp/status-monitor/claude-work` folder. Round 1 had already trusted that scratch workspace; no new trust prompt appeared in round 2. No live pane was captured or sent keys.

The probes sample the real tmux screen and the preview database's stored session state, not a fake runner. They use `psql -X`.

| Turn | Working latency | Idle latency | Turn duration |
|---|---:|---:|---:|
| Plain answer | 0.482 s | 4.396 s | 8.118 s |
| Foreground tool | 1.691 s | 5.275 s | 11.532 s |
| Long foreground readiness wait | 1.768 s | 5.139 s | 66.134 s |

The long turn stayed Working throughout, including 20 seconds at 30 columns with a truncated interrupt footer. The original narrow-terminal failure and its screen remain in `evidence/r2-narrow-timer-failure.log:1` and `test/fixtures/session_status/working_timer_only.txt:1`.

The permission dialog reached Waiting in **2.702 s**. It left Waiting **6.150 s** after approval, consistent with the approved two-read, three-second-tick rule. See `evidence/real-claude-permission-r2.log:1`. This does **not** satisfy the original epic's separate five-second clearance wording; that wording conflicts with the preserved two-read contract. No tick interval was changed to conceal the difference.

A background Bash clock printed the date every two seconds. All 78 samples after settling remained `idle|screen`. Quoting `esc to interrupt` above the idle box also remained idle. See `evidence/real-claude-background-r2.log:1`; the fake-runner regression separately proves idle even when the activity mark changes each tick.

Round 2 changes no rendered component or evidence copy. Round 1's before/after screenshots remain representative; no replacement screenshots were required by the brief. The new signal's output-age behavior is covered by the LiveView test above.

## Stored interface for later tickets

`lib/foreman/agent_session.ex:35` and migration `20261203170224_add_status_evidence_to_agent_sessions.exs:5` define these nullable fields:

| Field | Database type | Values or meaning |
|---|---|---|
| `report_state` | text | `working`, `idle`, `waiting.permission`, `waiting.question`, `waiting.usage_limit` |
| `report_seq` | bigint | Last accepted report counter; ingestion is later work |
| `report_at` | timestamp without time zone, microseconds | Report time |
| `status_signal` | text | `report`, `rule`, `screen`, `title`, `activity` |
| `status_rule` | text | Matched rule id, otherwise null |

`rule` includes `working`, `working_spinner`, and the existing waiting-rule ids. `screen` means idle from a prompt box. `title` means a working spinner only. No report endpoint or rule-made card was added.

Events are selected in `lib/foreman/session_status_observer.ex:68` and applied together at `lib/foreman/agent_sessions.ex:469`:

| Decision | Existing events |
|---|---|
| Working from report, rule, title, or activity | `output_changed` |
| Idle from screen or report, confirmed twice | `quiet`; initially starting rows first receive `output_changed` |
| Activity fallback idle | `quiet` at the existing 120-second threshold |
| Permission wait | `permission_prompt` |
| Question wait | `asked` |
| Usage-limit report | `usage_limit` |
| Permission absent twice | `prompt_cleared`, followed by the current decision's event |
| Question absent twice | `last_card_closed`, followed by the current decision's event |

A first absent read preserves waiting. Report conflict and prompt absence advance together. Stable status and evidence do not write `output_mark` or `output_at` each tick. The existing session-name advisory lock then row-lock order remains unchanged.

## Sequential self-review

All three axes reviewed the complete diff from `7babea9cee3ad9f00543731031a976beae6b9001`, including round 1 and uncommitted round 2. No review subagents ran.

- **Standards:** no Critical or Important finding. Removed two stale comments about capture calls and an old function arity. The duplicate shell-name list remains a minor maintenance issue. Details: `evidence/r2-review-standards.md:1`.
- **Spec:** fixed the real permission-footer mismatch and narrow timer-only mismatch, each with failing-first evidence and a real rerun. No unresolved blocking code finding. The original five-second permission-clear wording remains inconsistent with the approved two-read contract, as noted above. Details: `evidence/r2-review-spec.md:1`.
- **Risk:** migration round-trip, report-race guard, zero-update telemetry, and unchanged lifecycle tests pass. Existing 40P01 deadlocks are not claimed fixed; lock order is preserved and output-driven writes are removed. Details: `evidence/r2-review-risk.md:1`.

Later-ticket card creation, report ingestion, the complete evidence-line UI, and the epic's one-hour human audit were not judged as requirements of fm-w7e.2.

## Final gates

Tests used `MIX_TEST_PARTITION=status-monitor`, `TMPDIR=/private/tmp/status-monitor/`, PATH without Pi shims, and `--max-cases 4`. The test database was migrated. No mix command ran in the live checkout.

| Gate | Result and evidence |
|---|---|
| Focused status, monitor, migration, lifecycle, context, identity, and LiveView suites | **222 tests, 0 failures**, `evidence/r2-touched.log:1` |
| Compile with warnings as errors | Exit 0, `evidence/r2-gate.log:1` |
| Format and whitespace | Both exit 0, `evidence/r2-gate.log:2` |
| Python tests | **24 tests, OK**, `evidence/r2-python-tests.log:1` |
| Full suite, repeated on the final source | **5 properties, 1794 tests, 28 failures**, `evidence/r2-final-tests.log:469` and `r2-final-repeat-tests.log:469` |
| Round-1 pinned-base full suite | **5 properties, 1751 tests, 27 failures**, `evidence/baseline-tests.log` |
| Failure-name comparison | Only added raw failure is PaneEnvironmentTest; all other names match via `comm`, `evidence/r2-comparison.log:1` |
| PaneEnvironmentTest on pinned base, alone | **1 failure**, same shell-return assertion, `evidence/r2-base-pane-environment.log:225` |
| PaneEnvironmentTest on final tree, last isolated retry | **1 test, 1 failure**, same shell-return assertion, `evidence/r2-final-pane-retry.log:1`; an earlier isolated run passed in `r2-final-pane-environment.log:1` |
| CoordinatorIntegrationTest isolated retry | **2 tests, 0 failures**, `evidence/r2-coordinator-retry.log:1` |
| CLITransportTest isolated retry | **9 tests, 0 failures**, `evidence/r2-cli-retry.log:1` |
| `mix precommit --max-cases 4` | Stops at `%{operator_path: 1}`, exit 1; identical base hygiene result in `evidence/r2-base-hygiene.log:1` |

The full suite is **not all green**. Existing Linux-only command/journal tests, the macOS renamed-window test, SessionsTest launch failures, and the inotify test remain. The isolated base reproduction shows that the pane-environment failure is not caused by this change. The latest isolated retry still fails, so it is not counted as cleared. The combined base evidence (full suite plus the required isolated pane test) contains every final failure name; there is no demonstrated new regression. The earlier round-2 full run also had exactly the base's 27 failures (`evidence/r2-full-tests.log`).

Failing-first logs include `r2-red-star.log`, `r2-red-screen.log`, `r2-red-working.log`, `r2-red-capture.log`, `r2-red-real-timer.log`, and `r2-red-permission-footer.log`. Their green runs and the final focused gate are retained beside them.

## Cleanup and handoff

Preview PIDs 22590, 60101, and 7960 were stopped by PID. Claude pane PID 62194 and scratch tmux server PID 62049 were stopped by PID. Port 4812 has no listener and the scratch server is gone; see `evidence/r2-cleanup.log:1`. Probe processes exited. The temporary pinned-base archive inside this worktree was removed. Scratch configs, captures, and databases remain for diagnosis.

No live board restart, live database change, user-config change, default-server pane operation, CLI installation, commit, or ticket edit occurred. Progress events returned the known `stage: merged` overlay. The best-effort report sender was refused at stage `merged` with exit 3. The report file is the handoff artifact; no stage repair or retry was attempted.

Open follow-up for the coordinator: reconcile the original epic's permission-clear latency wording with its approved two-read contract. The ticket implementation, screen evidence, and final gates are ready for review.
