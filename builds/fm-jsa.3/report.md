# fm-jsa.3 report

Implemented in `feat/msg-queue`, without commits, pushes, ticket edits, deployment, or live-board access. Base and HEAD remain `87086d723087ee946e06f90ba98299534da4963b`.

## Changes

- Extended `queued_notes` for all six kinds, sender identity, hold deadline, and Enter time. Multiple messages can share a card.
- Replaced the old queue machine with the ten approved states. Regenerated `docs/machines/queued_note.md`.
- Added `QueuedNotes.enqueue(target, sender, kind, text, hold)` and `get/1`. Target accepts an `AgentSession` or `%{session: session, request_id: id}` with an optional subject ID. Sender is a session or nil for Ryan. Text includes its tag. Hold accepts seconds, `:default`, or `:infinity`. Defaults are 600 seconds for `note_to_all`, 60 for `cli_send`, and unlimited for the other kinds.
- Claims take the existing pane typing lock and a database advisory lock. A saved claim precedes every queue typing attempt. The typing function then reacquires its lock and performs its final checks. No queue code sends keys itself.
- Only a refusal before keys returns to waiting. `not_entered` and `failed_while_typing` are terminal.
- Added the ten-second start watch and an observer callback that retains short working turns between queue ticks. Startup recovery fails interrupted typing and ends interrupted Enter watches without replay.
- Preserved existing answer/relaunch routing and their queue behavior. Existing live-delivery fast paths remain unchanged. New page and CLI callers belong to later tickets.
- Updated the existing note line for the new stored names. No new page or browser check was needed.

The real run also exposed a prerequisite bug. A long prompt extended above the status reader's twelve-line region. The reader fell back to activity and marked the agent working during board typing. `SessionStatusRules` now requires the bottom border, rather than both borders, in that region. `test/foreman/long_prompt_status_test.exs:4` reproduces the captured failure and passes with the fix. Both final idle checks remain enabled.

## States and sender contract

The result names below are stored values available through `get/1`. Later tickets display them in their new callers. Existing queued-note lines retain their current layout.

| State | What moves a message into it | What the sender learns | Test in `test/foreman/queued_note_test.exs` |
|---|---|---|---|
| `waiting` | Enqueue, or refusal before keys | Nothing typed yet | `:11`, `:40`; enqueue at `message_queue_test.exs:307` |
| `typing` | Eligible target, empty preflight, pane available, durable claim | Attempt in progress | `:6`; persistence at `message_queue_test.exs:6` |
| `entered` | Typing function reports Enter | Text and Enter went in; watching for work | `:44` |
| `sent_started` | Working observed within ten seconds | Sent, started | `:76` |
| `sent_not_started` | Ten seconds pass, or restart after Enter | Sent, not started | `:90`, `:98` |
| `not_entered` | Read-back differs or cannot be read | Text may remain, no Enter; never retried | `:48` |
| `expired` | Hold deadline reached | Nothing typed | `:15` |
| `cancelled` | Withdrawal, or the question's card closes | Nothing typed | `:23`, `:71` |
| `session_ended` | Ordinary target ends before typing | Nothing typed | `:27` |
| `failed_while_typing` | Typing error, stale claim, or restart during typing | Result uncertain; never retried | `:52`, `:57`, `:98` |

Answer and relaunch notes remain waiting while their coordinator is ended, at `queued_note_test.exs:34` and `message_queue_test.exs:168`.

## Acceptance evidence

All paths below are in this worktree unless prefixed with `evidence/`.

| Ticket check | Evidence |
|---|---|
| Every state-table row and hold kind | `test/foreman/queued_note_test.exs:6-124`; six generated hold tests at `test/foreman/message_queue_test.exs:92`; explicit timeout override at `:109` |
| Waiting restart types once; typing restart never replays | `test/foreman/message_queue_test.exs:180`, `:196`; entered restart at `:84`; every terminal state at `:288` |
| Second question on a card, including one with an answer note | `test/foreman/message_queue_test.exs:205` |
| Existing answer and relaunch notes still work | `test/foreman/queued_notes_test.exs:100`, `:214`; `test/foreman/session_resume_test.exs:204`, `:414`; all included in the passing focused gate |
| Reversible migration | `test/foreman/message_queue_migration_test.exs:8` round-trips all five original states and retains the rows |

Rules have separate checks:

- No simultaneous claims for a pane: `message_queue_test.exs:231`.
- No claim while a non-queue caller holds the real typing lock: `guarded_delivery_test.exs:77`.
- Changed pane between preflight and claim: `message_queue_test.exs:267`. Stale source before keys: `guarded_delivery_test.exs:116`.
- Working, permission, usage-limit, and starting targets receive no attempt: `message_queue_test.exs:116`. Chat questions allow delivery at `:125`.
- Drafts wait and remain cancellable: `message_queue_test.exs:133`.
- Terminal typing results do not retry: `message_queue_test.exs:147`, `guarded_delivery_test.exs:177`.
- Read-back and final idle checks remain covered by `test/foreman/pane_typer_test.exs` and `guarded_delivery_test.exs:140`.
- A short working turn is not lost between queue ticks: `message_queue_test.exs:57`. A late tick honors a start observed before the deadline at `:44`.

Failing-first logs include `red-migration.log`, `red-machine.log`, `red-enqueue.log`, `red-claim.log`, `red-start-watch.log`, `red-short-turn.log`, `red-restart.log`, `red-long-status.log`, `red-moved-pane.log`, and `red-stale-source.log`. These record the actual failures, not reconstructed output.

## Real-pane checks

Only `msg-queue-scratch` was used. Claude Code 2.1.335 and Pi 1.0.0 ran with scratch configs. Pi used `--no-session --no-extensions --model openai-codex/gpt-6-astra`. No live pane was captured or typed into.

`evidence/real-queue.exs:1` runs the queue against real Claude, with the real screen-status observer and the isolated test database. It samples the observer every 300 ms to retain short turns; this is not a production-cadence latency measurement.

Final evidence on the final source:

- `evidence/final-real-claude-hold-2.log:7`: the long message waited while Claude worked. A separate one-second hold expired without a claim or keys.
- `:110`: the 1900-byte message reached `sent_started` after one typing attempt.
- `:129`: a draft held the next message waiting. Styled captures before and after were byte-for-byte equal.
- `evidence/final-real-claude.log:110` also records a successful 1900-byte run with the default 150 ms render delay. The positive-hold run used 500 ms.
- `evidence/real-pi-queue.log:1`: a real Pi queue message reached `entered`; its later draft stayed unchanged. This probe set the registered row idle after inspecting the idle pane. It verifies Pi transport, not report ingestion or automatic Pi start detection.

One later setup prompt returned `not_entered` at the default delay. Its text remained in the box without Enter. That process was stopped; no attempt was replayed. A fresh scratch session with the longer render delay passed. The log and capture remain as `final-real-claude-hold.log` and `seed-not-entered.txt`.

All scratch clients were stopped by their verified PIDs. The scratch server exited when its last client stopped. Copied credential files were removed. `evidence/scratch-cleanup.log:1` records the absent server.

## Migration and row inventory

Migration: `priv/repo/migrations/20261203191206_extend_message_queue.exs`.

| Existing state | New state | Synthetic round-trip rows | Possible live count |
|---|---|---:|---|
| queued | waiting | 1 | Unknown, zero or more |
| sending | typing | 1 | Unknown, zero or more |
| sent | sent_started | 1 | Unknown, zero or more |
| failed | failed_while_typing | 1 | Unknown, zero or more |
| withdrawn | cancelled | 1 | Unknown, zero or more |

No live counts were taken: the brief forbids touching `foreman_dev`. The migration has no row-count assumption and deletes no message. New sender and hold fields are null for old rows.

Downgrade restores the unique card index, so it requires no duplicate card IDs. New kinds become legacy answer notes; entered/sent states become sent, uncertain typing states become failed, and other terminal states become withdrawn. Text is retained. Downgrade removes the new metadata columns. Stop the old worker before migration; old code does not understand the new names.

## Sequential review

The three axes ran without subagents against the working diff from the pinned base. The brief prohibits commits, so the committed three-dot diff is empty. New files were reviewed too.

- Standards: fixed stale coordinator-only documentation, used the machine's declared initial state, and removed a narration comment. No Critical or Important finding remains. `evidence/review-standards.md`.
- Spec: fixed the moved-target race and the real long-prompt status bug. No Critical or Important finding remains. `evidence/review-spec.md`.
- Risk: added the shared typing lock around claims, then checked restart behavior, card multiplicity, migration rollback, existing callers, and short-turn observation. No Critical or Important finding remains. `evidence/review-risk.md`.

The existing lock scope is one board node. Recovery assumes one worker owns active attempts. These limits are unchanged, not multi-worker safety claims.

## Final gates

Every Mix run used `MIX_TEST_PARTITION=msg-queue`, `TMPDIR=/private/tmp/msg-queue/`, and PATH without the Pi shims. OTP is 29; this checkout has no `.tool-versions`. Only the isolated test database was created and migrated.

| Gate | Result |
|---|---|
| Focused changed behavior and callers | **325 tests, zero failures**, `evidence/final-focused.log:5` |
| Final full suite | **1911 tests, five properties, 27 failures**, `evidence/final-full.log:442` |
| Baseline full suite before changes | **1865 tests, five properties, 30 failures**, `evidence/base-tests.log` |
| New failure names | None. `comm -13 base-tests-names.txt final-full-names.txt` is empty in `new-failures.comm` |
| Compile, format, whitespace | All exit 0, `evidence/final-gate.log:1-3` |
| Python tests | **24 tests, OK**, `evidence/python-tests.log` |
| `mix precommit` | Stops at the existing `Repository hygiene failed: %{operator_path: 1}`. The pinned-base scan matches exactly; `precommit.comm` is empty |

The raw full-suite `comm -3` contains three baseline-only failures: the initial escript build timed out, CoordinatorIntegrationTest failed, and PaneEnvironmentTest failed. Final isolated runs pass AdoptEscriptTest, CoordinatorIntegrationTest, and CLITransportTest. PaneEnvironmentTest still fails intermittently on the same baseline shell-return assertion. Its latest isolated failure is retained in `final-pane_environment.log`; it is not claimed fixed. The full suite also retains the baseline renamed-window and platform-dependent failures. This is not an all-green repository gate.

No implementation finding remains open. Live row counts, later page/CLI integrations, and Pi report ingestion are not claimed verified here.

## Round 2: bounded read-back polling

The coordinator correctly rejected a fixed render sleep as sufficient protection against a transient incomplete screen. The earlier failed attempt was the short setup prompt, not the 1900-byte queue message, but the same one-read design could strand either. This round replaces that design rather than increasing its delay.

### Implementation and failing-first tests

`lib/foreman/pane_typer.ex:70-118` now reads immediately after the last chunk, then every 100 ms until equality or a two-second monotonic deadline. Unreadable captures can recover within that window. Enter follows the first equal read only if the fresh idle check also passes. Polling sends no keys and never retypes the text. Deadline expiry returns `not_entered`. The existing pane lock covers the whole window.

The timeout, monotonic clock, and wait function are injectable as `:readback_timeout`, `:readback_clock`, and `:readback_sleep`. The former final `:key_delay` sleep no longer controls this path. Chunk pacing remains unchanged.

`test/foreman/pane_typer_poll_test.exs` contains these fake-clock and fake-tmux checks:

| Check | Line |
|---|---:|
| Equal on the third read, one Enter, no polling keys | 5 |
| Never equal, full two-second window, no Enter | 21 |
| Human text added during the window, no Enter | 30 |
| Unreadable redraw recovers before the deadline | 40 |
| Unreadable through an injected 250 ms deadline | 46 |

All five failed on the old implementation in `evidence/r2-red-poll.log`. They pass after the change. Existing fake screens in PaneTyperTest, GuardedDeliveryTest, and GuardedContinueTest now retain their last frame for repeated reads, as a real terminal does. Their previous two-capture scripts otherwise crashed on the new polling behavior.

### Five real 1900-byte sends

`evidence/r2-real-five.exs` sent five separate messages consecutively through the real queue to one scratch Claude Code 2.1.335 session. It supplied only the scratch socket and command runner, with no typing-delay, timeout, or clock overrides. Each typed payload was exactly 1900 bytes, with one attempt and one Enter.

| Run | Stored result | Literal bytes | Enter count |
|---|---|---:|---:|
| 1 | sent_started | 1900 | 1 |
| 2 | sent_started | 1900 | 1 |
| 3 | sent_started | 1900 | 1 |
| 4 | sent_started | 1900 | 1 |
| 5 | sent_started | 1900 | 1 |

The result is **five of five**, recorded in `evidence/r2-real-five.log:1-61`. Each real run matched on its first read-back. Delayed equality and redraw recovery are demonstrated by the fake-clock tests, not claimed observed in those five runs. The screen observer sampled every 300 ms, as in round 1; this is not a production-cadence latency benchmark.

An initial probe stopped on its byte-count assertion even though delivery reached sent_started. Its generated input ended with a space, which the existing text validator trimmed to 1899 bytes. The proof now ends the payload with a period. The diagnostic remains in `r2-real-five-input-failure.log`; no failed delivery was retried or omitted from the five-run result.

The scratch client was stopped by its verified PID, 25104. The scratch server exited, and the copied scratch config was removed. `evidence/r2-cleanup.log` confirms no scratch server remains. No live pane or live database was touched.

### Round 2 gates and review

- Focused gate: **330 tests, zero failures**, `evidence/r2-final-focused.log`.
- Full suite: **1916 tests, five properties, 27 failures**, `evidence/r2-full.log`.
- `comm -3` against round 1's failure names is empty in `r2-vs-r1.comm`. Comparison against the original baseline adds no failure name, in `r2-new-failures.comm`.
- Compile, format, and whitespace checks all exit 0, in `r2-gate.log`.
- `mix precommit` still stops at the unchanged `operator_path: 1` hygiene finding. `r2-precommit.comm` is empty against the pinned-base hygiene result.
- Sequential Standards, Spec, and Risk review is in `evidence/r2-review.md`. No Critical or Important finding remains open.

No commits, pushes, ticket changes, or deployment occurred.

### Lesson follow-up for the coordinator

I treated a safely withheld Enter and a longer-delay successful probe as enough evidence, instead of addressing transient render lag before calling the work complete. No matching read-back lesson or hook was found in the scoped search.

check: better API and regression tests, `lib/foreman/pane_typer.ex` and `test/foreman/pane_typer_poll_test.exs`.

blocks: `Process.sleep(Keyword.get(opts, :key_delay, 150))` followed by a single read-back that ends a delayed render as `not_entered`.

passes: equality on the third read enters once; mixed text never gets Enter.

build state: built and verified red/green in this round. The coordinator should record the lesson ticket; this build's brief prohibits creating tickets.

## Try it — queued-note lines

**Preview left running:** http://localhost:4817 — app PID **2248**, listening on `127.0.0.1:4817`. PID file: `/private/tmp/msg-queue/preview.pid`. Working directory: `/Users/ryanmessner/dev/foreman-worktrees/msg-queue`.

### Isolation and fixtures

- Scratch database: `foreman_msg_queue_preview`.
- Environment: `/private/tmp/msg-queue/preview-env.sh`; seed: `/private/tmp/msg-queue/preview-seed.exs`.
- Config directory: `/private/tmp/msg-queue/preview-config`, with `repos = []`. Discovery and agent config directories are also isolated under `/private/tmp/msg-queue`.
- `FOREMAN_SESSION=try-it-fm-jsa.3`, `FOREMAN_ROLE=web`, `PREVIEW=1`. Queue workers and external writes are disabled; this preview is for the rendered copy, not another delivery proof.
- Both `FOREMAN_PLANNING_TMUX_SOCKET` and `FOREMAN_EXTERNAL_TMUX_SOCKET` are `msg-queue-scratch`. Its `preview-anchor` pane runs only `sleep 86400`, PID **898**.
- `claude` and `pi` both resolve first to `/private/tmp/msg-queue/preview-bin/` stubs, ahead of real clients. The stubs exit without running an agent. Erlang/Elixir add their own tool directories ahead of the launch PATH; neither supersedes these stubs.
- Seven ended build sessions, answered cards, and queued-note outcomes were seeded. The coordinator is held in working state. These are synthetic fixtures, not claims that the preview sent anything.
- `evidence/try-it-health.log` records the selected process environment, executable resolution and HTTP 200 for all seven session pages. `evidence/try-it-rows.log` records the isolated database name and persisted note states. Server log: `evidence/try-it-preview.log`.

### Pages and expected text

Paths below are relative to http://localhost:4817. `[time]` is the shared human timestamp and changes as the preview stays up.

| State | Page | Expected note line |
|---|---|---|
| Waiting answered note | `/sessions/a3000000-0000-4000-8000-000000000001` | The note to Queue coordinator waits until its prompt is idle. **Do not send** is the cancellation control (`#session-note-withdraw`). |
| `sent_started` answer | `/sessions/a3000000-0000-4000-8000-000000000002` | Sent to Queue coordinator [time], as a note with the question. |
| `sent_not_started` | `/sessions/a3000000-0000-4000-8000-000000000003` | Sent to Queue coordinator [time], as a note with the question. Queue coordinator did not start to work on it. |
| `not_entered` | `/sessions/a3000000-0000-4000-8000-000000000004` | The note to Queue coordinator was not sent: the text is in the prompt without Enter. |
| `failed_while_typing` | `/sessions/a3000000-0000-4000-8000-000000000005` | The note to Queue coordinator may not have been sent: tmux stopped while the board typed it. |
| `expired` (the cancelled/expired case) | `/sessions/a3000000-0000-4000-8000-000000000006` | The note to Queue coordinator was not sent. |
| Sent relaunch | `/sessions/a3000000-0000-4000-8000-000000000007` | Sent Queue coordinator the relaunch note [time]. |

The answer-note states also appear at **`/needs-you` → Recent outcomes**. Their selectors are `#recent-a3100000-0000-4000-8000-00000000000N-note`, with N = 1 through 6 matching the table. Relaunch-specific text is demonstrated on its ended-session page. The walkthrough opens Recent outcomes and checks the Not entered card there. It leaves the waiting note intact rather than clicking its cancellation button.

### Copy changes — uncommitted

HEAD remains the coordinator's `91aae8ae4c7c8d9f16b87ac5fd662674126d50b3`. Only two files differ:

- `lib/foreman_web/components/note_line.ex`: `sent_not_started` now says the coordinator did not start. `not_entered` now explicitly says the text remains in the prompt without Enter, using the state rather than depending on a separate reason string. The unused reason formatter was removed.
- `test/foreman_web/live/queued_note_live_test.exs`: two regressions exercise those states with no reason set.

The first run failed both new assertions (7 tests, 2 failures); after the copy fix, all 7 passed. Logs: `evidence/try-it-red-copy.log`, `evidence/try-it-green-copy.log`. The final related LiveView gate ran queued-note, session and Needs you tests: **59 tests, zero failures**, in `evidence/try-it-final-tests.log`. Formatting and `git diff --check` pass. `mix precommit` still stops at the existing `operator_path: 1` repository-hygiene finding (`evidence/try-it-precommit.log`). No unrelated fix or commit was made.

### Screenshots and visual review

`verify ui` passed every state at **1440×900 and 820×1180, light and dark**, plus an extra **390×844** check in both themes: **42 clean page captures**. Each had a connected LiveView and no console, page, network or LiveView errors. No layout findings or contrast warnings were reported.

All captures and result JSON files are copied under `evidence/try-it-ui/{viewport}-{theme}/`. I inspected every rendered note using the six native-resolution `*-note-review.png` sheets, plus full-page desktop/tablet/phone captures. The text and cancellation control remain readable, with no clipping or overlap. The expired wording does not falsely claim withdrawal. Review notes: `evidence/try-it-ui-review.md`.

Foreman uses `phx:theme=light|dark` in localStorage. Verify's matrix uses ReportSystem's `ihs-*` themes, so these were individual runs with `--local-storage phx:theme=light` or `dark`, not a misleading `--matrix` run. Every result's `computed_theme` was checked. This is not a claim that the ReportSystem-specific coverage metadata passes.

Reproduction pattern, substituting a table path and the required viewport/theme:

```sh
~/dev/work/tools/verify/bin/verify ui /sessions/a3000000-0000-4000-8000-000000000001 \
  --base-url http://localhost:4817 --viewport 1440x900 \
  --local-storage phx:theme=light \
  --worktree /Users/ryanmessner/dev/foreman-worktrees/msg-queue \
  --state 'Queued-note status samples, light' --expect '#session-note'
```

### Walkthrough and recording

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.3/walkthrough.json` — valid, eight steps. It visits all seven session states, then the answered-card view. Fixtures are already present, so `seed` is empty.

```sh
node ~/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-jsa.3/walkthrough.json \
  --url http://localhost:4817 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-jsa.3/evidence/try-it
```

**Result: exit 0; all eight checks passed.** Log: `evidence/try-it-walkthrough-confirmed.log`. Final video: **`evidence/try-it/page@5b0c47bb24cefbcd53932aba9cc1964c.webm`**. The earlier successful run's inspected frames are `evidence/try-it/frame-08.png` and `frame-16.png`; the narration panel does not cover the note line.

The first recording failed because Recent outcomes was clicked before the connected list loaded. The final walkthrough waits for `#inbox-empty` before opening it. The failed recording/log remain as diagnostics; use the final video named above.

### Stop by PID

The preview and its scratch anchor are intentionally still running. When finished:

```sh
kill 2248  # this preview's BEAM process; closes its endpoint and asset watchers
kill 898   # only the scratch preview-anchor sleep; the scratch tmux server then exits
```

Verify PID ownership before killing if time has passed. No broad process matching or default tmux socket is needed. The scratch database and `/private/tmp/msg-queue` fixtures are left for inspection. No live-board database, live agent pane, commit, push, ticket change, or deployment was touched in this try-it pass.
