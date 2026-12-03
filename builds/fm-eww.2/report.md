# fm-eww.2 build report

Implemented in `feat/last-screen`, against `038d2330b71ea9f48a497ea709fa391c7748af26`. No commits, pushes, ticket changes, or live-board deployment.

## Changed

- `SessionStatusObserver` keeps the screen, its read time, and its activity mark. It loads the saved capture once per session observation and updates that cache after its own saves. The monitor reuses status captures for persistence. Pi and shell panes capture only when no screen exists yet, or when 60 seconds have passed and their mark changed since the last capture.
- `Sessions.reconcile/2` saves observations after its session-row transactions finish. Periodic saves write only `session_captures`.
- `SessionCapturePolicy` declares the empty, poll, and final states. The capture store applies its rules and repeats the concurrent-write conditions in SQL. Monitor and page polls share a 60-second minimum interval, skip unchanged output, and cannot replace exit, Stop, or Park captures. Every stored screen is capped at 200 lines.
- Both board launch strings call `foreman session capture` after the agent command. A successful default-server exit capture fires the existing `exited` lifecycle event in a separate transaction. The pane remains open.
- The ended page places "Screen from <relative time>" and its source below the saved output. It uses the existing timestamp component with a full-time hover.
- Generated `docs/machines/session_capture_policy.md`. No schema changes or changes to Resume arguments, prompts, placement, or user settings.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| Changed output saves at most once per 60 seconds | `test/foreman/session_status_monitor_test.exs:191`, `:255`; shared-writer boundary at `test/foreman/session_captures_test.exs:89` |
| Ten idle sessions over ten minutes cause no saves | `test/foreman/session_status_monitor_test.exs:206` observes zero capture INSERTs across 200 three-second ticks after the initial screens |
| Monitor never replaces exit, Stop, or Park | `test/foreman/session_status_monitor_test.exs:245`, now with a stale monitor cache; stale-decision interleavings at `test/foreman/session_captures_test.exs:46` |
| Both board launch paths save on agent exit | Real scratch tmux, CLI, and endpoint tests at `test/foreman/session_exit_launch_test.exs:90` and `:113`; launch calls at `lib/foreman/session_launch.ex:189` and `lib/foreman/session_tmux.ex:663` |
| Default-server exit ends with reason exited while press enter remains | `test/foreman/session_exit_launch_test.exs:90` uses a nonzero agent exit and checks the saved output, ended row, and still-open pane text |
| Ended page shows screen age and source | `test/foreman_web/live/session_output_live_test.exs:181`; no-screen state at `:208`; rendered evidence below |
| Maximum 200 stored lines | `test/foreman/session_captures_test.exs:99` saves 240 lines and checks the exact final 200 |
| Capture writes stay outside monitor session transactions | `test/foreman/session_status_monitor_test.exs:455` checks `Repo.in_transaction?()` at each capture INSERT |

The first observation saves a screen when none exists. The idle check then proves that unchanged output causes no further saves. Monitor and open-page captures both retain the existing `poll` source, as specified by the design pack.

## tmux command counts

The tests count commands, not estimated calls.

- One working Claude/default session: two commands per tick, one pane listing and one capture. The save adds zero captures. See `session_status_monitor_test.exs:191`.
- Ten working Claude sessions over 100 ticks: 1,100 commands, comprising 100 listings and 1,000 captures. See `session_status_monitor_test.exs:77`.
- Two board sessions over two ticks: 12 commands, comprising two pane listings, two window listings, four captures, and four attachment checks. See `session_status_monitor_test.exs:455`.
- One working Pi or shell session over 100 three-second ticks: 105 commands, comprising 100 listings and five captures. The mark changes every tick. Captures occur at elapsed seconds 3, 63, 123, 183, and 243. See `session_status_monitor_test.exs:165`.
- An activity-only pane with no mark change over 120 seconds: one capture total. Its existing working-to-idle behavior is unchanged. See `session_status_monitor_test.exs:372`.

The SQL telemetry counter also checks ten changing sessions over 100 ticks: exactly ten `session_captures` reads and 50 save attempts. There are no per-tick capture-store reads after initialization. See `session_status_monitor_test.exs:125`.

## Verification

Commands ran in this worktree with `MIX_TEST_PARTITION=last-screen`, `TMPDIR=/private/tmp/last-screen/`, and Pi shims removed from PATH. No `.tool-versions` exists. The installed OTP release is 29. The test database is `foreman_test_last-screenlast-screen`.

| Gate | Result | Artifact |
| --- | --- | --- |
| Baseline full suite, before code changes | 5 properties, 2,126 tests, 28 failures | `evidence/baseline.log`, `evidence/baseline-failures.txt` |
| Final focused gate covering the changed behavior and launch compatibility | 144 tests, 0 failures | `evidence/r2-focused.log` |
| Final full suite, `mix test --max-cases 4` | 5 properties, 2,156 tests, 28 failures | `evidence/r2-full-suite.log`, `evidence/r2-failures.txt` |
| `comm -3 baseline-failures.txt r2-failures.txt` | Empty output. No added or removed failing tests | `evidence/r2-failure-diff.txt` |
| `mix precommit --max-cases 4` | Stops at unchanged hygiene failure: `%{operator_path: 1}` | `evidence/r2-precommit.log` |
| Base hygiene comparison | The base has one matching file, `tickets/fm-4sj.md`, which this branch does not change | `evidence/base-hygiene.txt` |
| `mix format --check-formatted` | Exit 0 | `evidence/r2-format.log` |
| `python3 -B -m unittest discover -s test/scripts` | 24 tests, OK | `evidence/python.log` |
| `git diff --check` | Exit 0 | Final shell gate |
| Browser verification | 36 pages clean, no console errors, page errors, failed requests, or LiveView faults | Six UI evidence folders below |

`CoordinatorIntegrationTest`, `PaneEnvironmentTest`, and `CLITransportTest` also passed together in a separate run, 15 tests with no failures. See `evidence/flake-reruns.log`. They are included in the final focused gate too.

Failing-first evidence is in `monitor-red.log`, `captures-red.log`, `launch-red.log`, and `output-red.log`. Further regression checks are in `pending-red.log`, `activity-red.log`, and `policy-state-red.log`. The final focused gate includes all their passing tests. The interleaving tests prove the SQL guard rejects a stale poll even after its earlier read allowed a save.

## UI checks

The preview used port 4819, scratch database `foreman_last_screen_preview`, a scratch config directory, stub Claude and Pi executables, and `last-screen-scratch` as both tmux sockets. It ran in web-only preview mode with workers disabled.

Every folder below contains six screenshots plus `result.json` and `summary.md`. Each call used `verify ui --viewport <size> --local-storage phx:theme=<theme>`. I inspected all 36 screenshots in the six corresponding contact sheets. Captions remain readable in both themes and wrap on the phone width. The terminal keeps its existing horizontal scrolling. The no-screen state remains unchanged.

| Size | Light | Dark |
| --- | --- | --- |
| 1440x900 | [Screenshots](evidence/ui-1440x900-light/) · [Contact sheet](evidence/ui-1440x900-light-contact.png) | [Screenshots](evidence/ui-1440x900-dark/) · [Contact sheet](evidence/ui-1440x900-dark-contact.png) |
| 820x1180 | [Screenshots](evidence/ui-820x1180-light/) · [Contact sheet](evidence/ui-820x1180-light-contact.png) | [Screenshots](evidence/ui-820x1180-dark/) · [Contact sheet](evidence/ui-820x1180-dark-contact.png) |
| 390x844 | [Screenshots](evidence/ui-390x844-light/) · [Contact sheet](evidence/ui-390x844-light-contact.png) | [Screenshots](evidence/ui-390x844-dark/) · [Contact sheet](evidence/ui-390x844-dark-contact.png) |

The same filenames identify each state in every folder:

| State | Screenshot filename | Session URL suffix |
| --- | --- | --- |
| Monitor poll | `01-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000001?tab=output` |
| Agent exit | `02-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000002?tab=output` |
| Stop | `03-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000003?tab=output` |
| Park | `04-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000004?tab=output` |
| Open-page poll | `05-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000005?tab=output` |
| No screen | `06-sessions_00000000_0000_4000_8000_0000000.png` | `/sessions/00000000-0000-4000-8000-000000000006?tab=output` |

The preview PID was 11605. I stopped it by PID and confirmed port 4819 no longer answers. The scratch launch tests cleaned up their tmux server. No real agents or live tmux panes were used for the feature checks.

## Review

I ran the axes sequentially against the specified base, including uncommitted work. No subagents were used.

### Standards

Fixed an Important finding by moving capture precedence and throttling onto `Foreman.SessionCapturePolicy`. Reviewing its generated table exposed a state-specificity mistake in the first draft. Direct tests now cover every terminal source from every state, and the regenerated table matches the policy. No Critical or Important findings remain. See `evidence/review-standards.md`.

### Spec

Every fm-eww.2 acceptance line has evidence above. The initial-screen behavior and shared `poll` source are explicit. No Critical or Important findings remain. The skills-repo launcher and recovery banner remain outside this ticket. See `evidence/review-spec.md`.

### Risk

Fixed an Important regression where a failed added capture blocked Pi/activity-only status observation. The failing test showed `starting` instead of `working`. Status observation now continues without saving a failed read. SQL interleaving tests protect final captures and the shared interval. Transaction instrumentation checks that monitor capture INSERTs do not run inside session transactions.

The additional shell command exposed macOS reporting `/bin/sh` as `bash`. The environment test accepts either name on macOS and still checks the shell-returned marker. Existing capture-count and close-save tests now assert the requested new behavior. No Critical or Important findings remain. See `evidence/review-risk.md`.

## Round 2

The coordinator found two Important cost regressions. The first implementation limited writes but left new database reads and tmux processes on the three-second polling path. Both findings are fixed.

1. The observer loads the saved capture once and retains it in its per-session state. `SessionCaptures.save_observations/1` uses that snapshot and returns the updated snapshot after successful saves. It no longer calls the public save path that rereads the database on each tick. The SQL conflict guard remains authoritative if another caller saves a screen.
2. Activity-only sessions capture only on first observation or after 60 seconds with a changed mark. Skipped captures retain the mark of the last successful capture. A change observed at second 59 is therefore still captured at second 60. Claude status capture conditions are unchanged.

Tests came first. The capture-read test failed with 2,000 reads instead of ten. The Pi and shell tests each failed with 100 captures instead of five. See `evidence/r2-reads-red.log` and `evidence/r2-captures-red.log`. The passing cost gate is `evidence/r2-cost-green.log`, with 56 tests and no failures.

The final focused gate passed 144 tests. The final full suite has exactly the same 28 failures as the original baseline. The comparison file is empty. Precommit still stops at the same unrelated hygiene finding, and formatting passes. Round 2 changes no UI, launch commands, policy machine, or transaction boundary. The round 1 screenshots remain the UI evidence.

The follow-up review checked Standards, Spec, then Risk. No Critical or Important findings remain. Stale-cache tests now cover external exit, Stop, and Park saves after the monitor cache was populated. See `evidence/r2-review.md`.

The lesson check is implemented in `test/foreman/session_status_monitor_test.exs`: repeated capture reads and per-tick activity-only captures fail explicit cost assertions. A repeat-check search found no existing check for this monitor budget. The brief assigns ticket creation to the coordinator, so no lesson ticket was created here. The coordinator can record the built check using the proposal in `evidence/r2-review.md`.

## Open items

The 28 baseline failures and the existing hygiene finding remain. Their exact names are in `evidence/baseline-failures.txt`. This work does not repair them. The precommit alias is therefore not green, but its failure is unchanged, and its remaining gates ran separately.

No build decisions remain open. No new tickets were created. The live board was not deployed, restarted, or used for feature tests. The coordinator still owns ticket closure and any commit.

## Merged-main verification

Checked merge `6eedcdb`. There were no unresolved files or conflict markers. The first full run found two regressions beyond main's 27 known failures: both agent-report tests crashed because the merged observer used `screen_at` for two different clocks.

The fix preserves both behaviors. `screen_changed_at` tracks when output changed, for report freshness. `screen_at` still tracks successful capture reads, for the 60-second capture budget. A new regression test also caught unchanged rereads incorrectly making a newer report stale. Before the fix, that test and the two existing report tests failed; afterward all three passed. Evidence: `evidence/merged-clock-red.log` and `evidence/merged-focused-final.log`.

Final checks:

- `MIX_ENV=test mix ecto.migrate`: passed (`evidence/merged-migrate.log`).
- Focused suites, including session-page, pane-reader, report, monitor-cost and CLI tests: **336 tests, zero failures**.
- Full suite: **5 properties, 2,240 tests, 27 failures**. The failing test names exactly match `/private/tmp/main-health/failures.txt`; `evidence/merged-final-failure-diff.txt` is empty. This supersedes the earlier 28-failure baseline above.
- Formatting and `git diff --check`: passed. `mix precommit --max-cases 4` still stops at the unchanged `operator_path` hygiene finding in `tickets/fm-4sj.md`.
- The shared output-tab path in `lib/foreman_web/pane_reader.ex` calls `SessionCaptures.save/4`. It therefore uses the declared capture policy and SQL conflict guard: changed output only, at least 60 seconds between poll saves, and no replacement of exit/Stop/Park saves. The reader's local ten-second save-request cadence does not bypass that persistence policy. No change to this shared path was needed.

The coordinator subsequently committed the timestamp fix and merged main again. The current verification below is on that committed merge; no uncommitted changes remain.

## Try it

**Preview left running:** http://localhost:4819

**Current preview HEAD: `6a1005a3a80c49fc0891ef15c78c6e04f7c2ea27`.** The second merge was clean: no conflict markers or unresolved files. No code changes or commits were needed in this follow-up.

Both preview and test migrations passed (`try-it-2-preview-migrate.log`, `try-it-2-test-migrate.log`). Focused verification passed **413 tests**, including rule-made cards, session pages, shared pane reader, report freshness, and monitor cost tests. The two launch integration tests passed separately: **415 tests total, zero failures in the final runs**. See `evidence/try-it-2-focused.log` and `evidence/try-it-2-exit-focused-final.log`. The full suite was not rerun for this second merge.

The capture remains shared: `SessionStatusObserver` derives the rule decision from its existing screen, `AgentSessions.observe_status/7` passes that decision to `SessionWaiting.observe_rule/3`, and persistence uses the cached screen. Passing command-count assertions remain **100 listings + 1,000 captures** for ten working Claude sessions over 100 ticks; **100 listings + 5 captures** for one working Pi or shell; and **10 capture reads + 50 save attempts** for ten changing sessions over 100 ticks. No second rule-card capture was added.

The launch tests hard-code the preview's socket name and tear down their server. They were isolated under `/private/tmp/last-screen/exit-check-2`. An initial environment-only isolation attempt timed out because the board runner deliberately strips `TMUX_TMPDIR`; a temporary tmux wrapper enforced the isolated socket root, and both tests passed. The transient extra test pane from the first attempt was stopped by PID. Preview tmux PID 63151 and producer PID 63152 remained running throughout. No source changes were made to address this test-environment issue.

It uses database `foreman_last_screen_preview`, `PREVIEW=1`, `FOREMAN_ROLE=web`, scratch configuration and discovery directories, and no-op Claude/Pi stubs under `/private/tmp/last-screen/preview/bin`. Both tmux socket settings are `last-screen-scratch`. The process environment contains `FOREMAN_SESSION=try-it-fm-eww.2`. Other runtime workers and asset watchers are disabled; the real `Foreman.SessionMonitor` is explicitly supervised for the live-pane demonstration. External writes are refused in preview mode.

Running processes:

| Process | PID / identity |
| --- | --- |
| Phoenix / BEAM | **10075** |
| Scratch tmux server | **63151**, socket `last-screen-scratch` |
| One-line-per-second producer | **63152**, pane `%0`, window `last-screen-try-it:live` |
| Session monitor, inside BEAM | `#PID<0.713.0>` |

Previous preview PID 66153 was stopped by PID before migration; startup PID 63155 had already exited. Browser, recording, and verification processes have finished. Current evidence: `evidence/try-it-2-pids.txt` and `evidence/try-it-2-server.log`.

The six ended sessions are seeded fixtures. Their pages check the rendering of each capture reason; the video does not execute real agent exits, Stop, or Park. Monitor and open-page fixtures both use the existing `poll` source. The live seventh session is observed and saved by the real monitor.

Each saved-screen caption begins **“Screen from … ago”**, with a full timestamp on hover. The age increases normally.

| Source | URL | Expected source text |
| --- | --- | --- |
| Monitor | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000001?tab=output | saved 60 s before the session ended. |
| Agent exit | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000002?tab=output | saved when the agent exited. |
| Stop | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000003?tab=output | saved when you pressed Stop. |
| Park | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000004?tab=output | saved when the session was parked. |
| Open page | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000005?tab=output | saved 60 s before the session ended. |
| No screen | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000006?tab=output | No output was saved for this session. No saved-screen caption. |
| Live monitor | http://localhost:4819/sessions/22222222-2222-4222-8222-000000000007?tab=output | Numbered `Live monitor line` output, produced once per second. |

Before opening the live page, two database snapshots showed monitor saves **60.212914 seconds apart**, advancing from line **31 to 91**. Both had reason `poll`; the later screen contained 92 lines. Evidence: `evidence/try-it-monitor-before.json`, `evidence/try-it-monitor-after.json`, and `evidence/try-it-monitor-check.txt`. To inspect continued saves without opening the page:

```sh
PGPASSWORD=postgres psql -X -h localhost -U postgres -d foreman_last_screen_preview \
  -c "SELECT captured_at, reason, right(output, 120) FROM session_captures WHERE session_id='22222222-2222-4222-8222-000000000007';"
```

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-eww.2/walkthrough.json`. It has seven steps and no additional seed commands because the running preview is already seeded. I inspected the actual DOM before writing its checks (`evidence/try-it-2-dom-checked.jsonl`). All seven pages were checked again by the new recording.

Recording command:

```sh
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-eww.2/walkthrough.json \
  --url http://localhost:4819 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-eww.2/evidence/try-it-2
```

**Result: all seven steps completed; all checks passed (recording exit 0).** The new video is `/Users/ryanmessner/dev/foreman/builds/fm-eww.2/evidence/try-it-2/page@adc9b88bc0e385824a8062698e037ad4.webm`. Recording output is in `evidence/try-it-2-record.log`. I inspected the video contact sheet at `evidence/try-it-2-contact.png`; the saved-screen captions remain visible beside the walkthrough panel.

For an interactive replay, replace `record` with `play` and omit `--out`.

To stop the preview by PID, first check the identities with `ps -p 10075,63151,63152 -o pid,ppid,comm`, then run:

```sh
kill 10075 63151
```

Stopping the scratch tmux server also terminates its producer pane. If producer PID 63152 remains, stop it with `kill 63152`. Do not use a broad process-name kill. The scratch database and evidence are retained.

Startup environment and seed script: `/private/tmp/last-screen/try-it-env.sh` and `/private/tmp/last-screen/try-it-preview.exs`. No live board, live tmux server, real agent, commit, push, or ticket closure was used for this follow-up.
