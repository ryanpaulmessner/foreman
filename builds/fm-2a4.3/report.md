# fm-2a4.3 build report

Implemented on `feat/seen`, against `038d2330b71ea9f48a497ea709fa391c7748af26`. No commits, ticket changes, deployment, or live-board database writes.

## What changed

- Added nullable `agent_sessions.seen_at` in its own reversible migration. No backfill.
- Added `Foreman.SessionSeen.seen?/5`. It combines the pane, client facts, per-client confirmation, and a qualified board signal. Terminal confirmation uses the existing `SessionStatusConfirmation` machine.
- Added one `list-clients` command per distinct socket per tick. The monitor keeps the existing pane and window listings and lock order. A client or listing error writes no seen times and resets terminal confirmation.
- Added `AgentSessions.mark_seen/2`. It takes the existing name lock before the row lock and changes only `seen_at`. It writes when `seen_at` is nil or older than `state_at`, never on every unchanged tick. A stale pane observation cannot mark a replacement pane.
- Moved the output hook into `assets/js/pane_output.js` and added focus and blur signals. `SessionSeenDwell` requires two continuous seconds of visible, focused output. Leaving the tab or session cancels that dwell. Its generated document is `docs/machines/session_seen_dwell.md`.
- No new labels, controls, styles, or notifications. Manual row actions and Done remain for the next ticket.

## Acceptance evidence

Paths below are relative to this worktree unless they start with `evidence/`, which means this report's folder.

| Ticket check | Evidence |
| --- | --- |
| Pure decision, one test per rule | `test/foreman/session_seen_test.exs:5,10,14,18,22`. Also tests explicit blur, another pane or client, and a client that disappears. |
| Both servers, second tick, no other pane | `test/foreman/session_seen_monitor_test.exs:6`. Four rows across two servers; only the active pane on each server gets a time. |
| Focused, visible output for two seconds; background and other tabs do not count | `test/foreman_web/live/session_seen_live_test.exs:25,44,58,91`; `evidence/browser-seen.log`. Chromium and scratch Postgres confirm unseen at one second, seen after 2.5 seconds, no mark on Details or after blur, and a mark after focus returns. |
| One extra command per server per tick | `test/foreman/session_seen_monitor_test.exs:6`; `test/foreman/session_status_monitor_test.exs:120`; `test/foreman/session_output_observer_test.exs:87`. The last check uses a real scratch server shared by both labels and gets one client read. |
| A tmux observation error keeps seen times unchanged | `test/foreman/session_seen_monitor_test.exs:38,65`; malformed client output also fails closed in `test/foreman/session_clients_test.exs:29`. |
| Reversible migration without backfill | `test/foreman/session_seen_migration_test.exs:8`. Runs up and down on a schema containing an existing row, checks nullable timestamp type, and checks that the old row survives unchanged. |

Additional checks cover write suppression and lock order in `test/foreman/session_seen_store_test.exs:5`, replacement panes at line 41, and a lifecycle change while the pane stays in front in `test/foreman/session_seen_monitor_test.exs:86`.

Failing-first evidence is in `evidence/seen-red.log`, `monitor-red.log`, `page-red.log`, and `dwell-red.log`.

## Real tmux check

`evidence/focus.py` attaches a client through a PTY on `seen-scratch`, selects pane `%1`, and sends focus-in and focus-out terminal sequences. `evidence/tmux-focus.log` records the result.

With focus events on, `client_flags` includes `focused` after focus-in and omits it after focus-out. `pane_id` and `window_id` identify the selected pane and window in that client's session.

With focus events off, the flags can still contain `focused`, or retain the previous blur. They are not a reliable focus fact. The adapter reads `focus-events` in the same command and uses the client's activity within ten seconds when it is off. Explicit blur with focus events on never falls back to activity.

## Screenshots

Ran `verify ui` for `/sessions` and `/sessions/11111111-1111-4111-8111-111111111111`, with `--viewport` and `--local-storage phx:theme=<theme>`. All 12 runs were clean. I inspected both images in every before and after cell.

Each folder below contains `01-sessions.png`, `02-sessions_11111111_1111_4111_8111_1111111.png`, and the verify result and summary.

| Size and theme | Before folder | After folder |
| --- | --- | --- |
| 1440x900 light | `evidence/screenshots/before-1440x900-light/` | `evidence/screenshots/after-1440x900-light/` |
| 1440x900 dark | `evidence/screenshots/before-1440x900-dark/` | `evidence/screenshots/after-1440x900-dark/` |
| 820x1180 light | `evidence/screenshots/before-820x1180-light/` | `evidence/screenshots/after-820x1180-light/` |
| 820x1180 dark | `evidence/screenshots/before-820x1180-dark/` | `evidence/screenshots/after-820x1180-dark/` |
| 390x844 light | `evidence/screenshots/before-390x844-light/` | `evidence/screenshots/after-390x844-light/` |
| 390x844 dark | `evidence/screenshots/before-390x844-dark/` | `evidence/screenshots/after-390x844-dark/` |

All six Sessions-page comparisons are pixel-identical. The detail page differs only in the existing relative update time as time passed. Layout, text, controls, and output are unchanged. The existing tall mobile navigation remains unchanged.

The preview used port 4820, `foreman_seen_preview`, a scratch config directory, stub agent executables, and `seen-scratch` for both sockets. Server PID 18852 and launcher PID 16154 have exited. I stopped the server by PID and killed only the scratch tmux server. Port 4820 no longer has a listener.

## Review

Ran Standards, Spec, and Risk sequentially without subagents. Full findings and re-review are in `review.md`.

- Standards: fixed a confirmation reset that bypassed the machine. No Critical or Important findings remain.
- Spec: deduplicated aliases of one tmux socket. The browser probe found a Critical dwell bug after a completed look. The specific keep-watching transition outranked the grouped stop transition. An explicit guarded transition and off fallback fix it. The regression failed before the fix and the original browser probe now passes.
- Risk: bound dwell to session identity, rejected old timer tokens, and updated command-count tests without removing their existing checks. Real Repo-query tests prove name lock before row lock before write, with no lifecycle-field changes. No Critical or Important findings remain.

Later-ticket UI, notifications, and repairs to existing platform failures were outside this review's scope.

## Final gates

Tests used `MIX_TEST_PARTITION=seen`, `TMPDIR=/private/tmp/seen/`, PATH without the Pi shims, and `--max-cases 4`. The checkout has no `.tool-versions`; Elixir reported OTP 29. Created and migrated only the isolated test database before the baseline run.

| Gate | Result |
| --- | --- |
| New and directly affected tests, including output and session pages | 88 tests, 0 failures. `evidence/touched-tests.log` |
| Full baseline before changes | 5 properties, 2126 tests, 29 failures. `evidence/base-tests.log` |
| Final full suite | 5 properties, 2151 tests, 28 failures. `evidence/final-tests-r4.log` |
| Failure comparison with `comm` | No new failures. `evidence/new-failures.txt` is empty. One baseline-only failure was the existing LockedReply test. |
| CoordinatorIntegrationTest, PaneEnvironmentTest, CLITransportTest, each rerun alone | 2, 1, and 12 tests respectively, all passing. `evidence/retry-*.log` |
| Compile with warnings as errors, formatting, `git diff --check` | Passed. |
| Python script suite | 24 tests passed. `evidence/python-tests.log` |
| `mix precommit --max-cases 4` | Stops at the existing hygiene failure, `%{operator_path: 1}` in `tickets/fm-4sj.md`. |
| Hygiene compared with base contents | Same finding. The checker scanned the fixed base's git blobs. `comm -3` produced an empty `evidence/precommit-delta.txt`. |

The remaining 28 failures are all in the baseline: Beads command, lock and sync tests on macOS; session launch tests without Claude on PATH; the renamed-window test; the inotify test; and the snooze CLI wait test. Their full names are in `evidence/final-failures.txt`. Precommit is not green overall; its failure is unchanged, and the later gates were run separately.

No new work needs a ticket. No production deployment or live-session acceptance run was attempted.
