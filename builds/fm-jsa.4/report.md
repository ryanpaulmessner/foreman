# fm-jsa.4 report

Implemented in `feat/ask-waits`. HEAD remains `f286ded45dd2bac4e9ea7577156cccae4f844be9`. No commits, pushes, ticket changes, deployment, live database access or live-pane input.

## Changes

- `CardMessages.ask` now enqueues a `card_question`. The existing repository transaction permits one active question per card. It no longer types directly.
- The card reads waiting and delivery results from the queue. Reloads and worker recovery retain them. Ask stays disabled while a question is active, including when the text-box hook runs.
- Cancel withdraws only the named card's waiting question and restores its original text. A nullable `question_text` column preserves line breaks and trailing spaces separately from the single-line transport text.
- Enter appends the question to the thread in the same transaction as the queue transition. Closing or answering a card cancels its waiting question and appends the required explanation.
- The new component shows the specified result lines and Focus terminal controls. Rule-made session-waiting cards have no Ask button.
- `CardAsk` now declares `queued` and `cancelled` page events. Regenerated `docs/machines/card_ask.md`.

Migration: `priv/repo/migrations/20261203220145_preserve_card_question_text.exs`. Run it before starting this code. Existing rows keep their transport text and use a fallback when `question_text` is null. Downgrade removes only the new original-text column, not messages.

A snoozed card shows the existing "Snoozed until" result and appears in the folded Snoozed group. Its question still waits in the queue. Undo restores the waiting line and Cancel. A later agent reply follows the existing wake rule.

## Acceptance evidence

Paths below are relative to this worktree unless they start with `evidence/`, which is beside this report.

| Acceptance | Evidence |
| --- | --- |
| Ask from a working session shows waiting and Cancel | `test/foreman_web/live/card_questions_test.exs:30`; stored working status is explicit |
| One question per card, with clear refusal of a second Ask | `test/foreman/card_question_queue_test.exs:36`; `test/foreman_web/live/card_questions_test.exs:146` |
| Idle sends once and adds the question to the thread | `test/foreman/card_question_queue_test.exs:41`; `test/foreman_web/live/card_questions_test.exs:65`; `evidence/real-proof.log:1` |
| Cancel restores text and types nothing | `test/foreman/card_question_queue_test.exs:104`; exact multiline text at `:118`; LiveView at `card_questions_test.exs:52`; real browser hook check in `evidence/cancel-browser.log:1` |
| Reload and worker restart retain waiting | `card_questions_test.exs:30`; `card_question_queue_test.exs:77` |
| Sent, not started; not entered; failed while typing | Three generated LiveView tests at `card_questions_test.exs:172`, including copy, style, Focus terminal and reload |
| Session ended shows its copy field | `card_questions_test.exs:103`; repeated Ask does not duplicate the field at `:127` |
| Card answered or closed first | `card_question_queue_test.exs:124` and `:70`; closed-thread LiveView at `card_questions_test.exs:220` |
| Snooze does not cancel a waiting question | `card_questions_test.exs:204` |
| Browser states at both required widths and themes | All six viewport/theme folders listed below, plus the closed-card captures |

Failing-first logs include `red-enqueue.log`, `red-one-waiting.log`, `red-thread.log`, `red-closed.log`, `red-waiting-ui.log`, `red-cancel.log`, `red-page-machine.log`, `red-original-text.log` and `red-repeat-ended.log`. Additional end-state tests exercise the completed component; those individual render branches do not each have a separate failing-first log.

## Real Claude check

`evidence/real-proof.exs` runs against the isolated test database and `tmux -L ask-waits-scratch`. The stored status comes from `SessionStatusObserver`, sampled every 300 ms. It does not manually mark the target idle.

`evidence/real-proof.log:1-10` records:

- Ask while Claude works remains waiting.
- After idle, the queue types the tagged question and presses Enter once. The result is `sent_started`, and the thread contains the question once.
- A draft holds the next question. Styled captures before and after match exactly.
- Cancel returns the original question and leaves the draft unchanged, without another typing attempt.

Claude Code was 2.1.336. This proves transport and stored-status behavior, not production polling latency. Initial scratch authentication setup required a fresh credential; those setup attempts sent no question. The successful client was stopped by PID 73551. Temporary credential files were removed, and the scratch server exited.

## Browser evidence

The preview used port 4822, database `foreman_ask_waits_preview`, a scratch config directory, both tmux sockets set to `ask-waits-scratch`, and `claude` and `pi` stubs first on PATH. `PREVIEW=1` and the web role blocked external writes. Fixtures are synthetic. The waiting fixture survived preview process restarts.

Final `verify ui` produced 30 clean captures, five states at 1440x900, 820x1180 and 390x844 in light and dark. No console, page, network or LiveView errors or layout findings were reported. There are 75 contrast warnings on disabled Ask, Wrong question and Withdraw controls. The same selectors and contrast ratios appear in the baseline captures. No new result-line contrast warning appeared. I inspected every state in the six final review sheets.

Folders and sheets:

- `evidence/final-ui-1440x900-light/` and `evidence/final-ui-1440x900-light-review.png`
- `evidence/final-ui-1440x900-dark/` and `evidence/final-ui-1440x900-dark-review.png`
- `evidence/final-ui-820x1180-light/` and `evidence/final-ui-820x1180-light-review.png`
- `evidence/final-ui-820x1180-dark/` and `evidence/final-ui-820x1180-dark-review.png`
- `evidence/final-ui-390x844-light/` and `evidence/final-ui-390x844-light-review.png`
- `evidence/final-ui-390x844-dark/` and `evidence/final-ui-390x844-dark-review.png`

Each folder's screenshots 01 through 05 show waiting, sent and started, sent but not started, not entered, and session ended, respectively. The cancellation explanation in Recent outcomes required a click, so Playwright captured it separately as `evidence/cancelled-{1440,820,390}-{light,dark}.png`. I inspected all six, summarized in `evidence/cancelled-review.png`. `evidence/cancelled-browser.log` records no page errors.

The pinned-base card modules were loaded into a separate scratch preview process for comparison, without reverting worktree files. Six `baseline-ui-*` folders contain clean `verify ui` page checks. The interactive refusal captures are `evidence/baseline-{1440,820,390}-{light,dark}.png`, inspected in `evidence/baseline-review.png`. These were captured from the base revision after implementation, not earlier in time. The preview write guard causes "The board cannot reach the session", rather than the live "prompt busy" reason. They demonstrate the old red refusal UI, not a real busy-pane baseline.

`evidence/capture.cjs` captures the interactive states. `evidence/cancel-browser.log:1` additionally proves that typing while waiting cannot enable Ask, and Cancel restores the saved text and enables Ask.

Preview PIDs 33248, 91063 and 81763 were stopped by PID. `evidence/cleanup.log` confirms no scratch tmux server and no HTTP server on 4822. The scratch database remains for inspection.

## Sequential review

Reviewed Standards, then Spec, then Risk, without subagents. Details are in `evidence/review-standards.md`, `review-spec.md`, `review-risk.md` and `final-review.md`.

- Standards: fixed stale CardAsk documentation. No Critical or Important finding remains.
- Spec: fixed loss of original multiline text and duplicate copy-field IDs after an ended-session result. Both fixes have failing regressions. Added explicit snooze and answered-card checks.
- Risk: retained the queue's claim and terminal-state rules. Card closure follows the existing session update before taking queue-row locks. Answer-note queries still exclude card questions. The focused gate covers existing answer, relaunch, request and snooze callers.

The existing session/advisory-lock deadlock is not fixed here. Multi-worker queue ownership and later epic callers remain outside this ticket. No new implementation finding remains open. The baseline screenshot and failing-first evidence limits above are not broader verification claims.

## Final gates

All test runs used `MIX_TEST_PARTITION=ask-waits`, `TMPDIR=/private/tmp/ask-waits/`, PATH without Pi shims, and `--max-cases 4`. OTP is 29; the checkout has no `.tool-versions`.

| Gate | Result |
| --- | --- |
| Focused changed modules and callers | 241 tests, zero failures, `evidence/final-focused.log` |
| Final full suite | 2225 tests, five properties, 27 failures, `evidence/final-full.log` |
| Pre-change full suite | 2209 tests, five properties, 27 failures, `evidence/base-tests.log` |
| Sorted failure-name comparison | `comm -3` is empty, `evidence/full.comm` |
| Known flaky suites, each run alone | PaneEnvironmentTest 1/0; CoordinatorIntegrationTest 2/0; CLITransportTest 14/0, `evidence/final-*.log` |
| Compile, format, whitespace | Exit 0, `evidence/final-gates.log` |
| Python tests | 24 tests, OK, same log |
| CSS tokens | Clean with the worktree's pinned Tailwind 4.1.12; zero added tokens and zero skipped dynamic tokens, `evidence/css-tokens.log` |
| `mix precommit --max-cases 4` | Stops at the existing `operator_path: 1` hygiene finding. The pinned-base scan matches exactly; `evidence/precommit.comm` is empty. |

This is not an all-green repository gate. All 27 full-suite failures predate this work, and the final failure-name sets match exactly.

## Round 2

Base: the coordinator's merge commit `e00305d0708151b09c1703ae0011328bce450cf9`.

### Fix: hook and report cards keep Ask

In round 1, I hid Ask on every `session_waiting` card. Main's rule is narrower: only a rule-made card (`facts.source == "rule"`) has no note box, no Ask and no Wrong question. That card already has its own footer clause, `footer(%{request: %{facts: %{"source" => "rule"}}})` in `lib/foreman_web/components/open_card.ex`. Hook and report cards use the general footer. The fix removes my extra `:if={@request.kind != "session_waiting"}` from the Ask button, so the rule-made clause is again the only place that drops Ask.

Tests first, in `test/foreman_web/live/needs_you_live_test.exs:123` (one test each for a hook card and a report card):
- Main's existing assertions failed on the merged tree (`evidence/r2-red-existing.log`: 2 tests, 2 failures).
- I added a queue check to the same test, and it failed before the fix (`evidence/r2-red-queue.log`). The card is asked by a working session. Ask from the `#waiting-<id>` form stores one waiting `card_question` and shows the waiting line, and the thread stays empty. Once the session is idle, two queue runs type the stored text exactly once. The question then appears in the thread, and the card stays pending.
- After the fix: `evidence/r2-green.log` (Needs you, 29 tests, 0 failures). Final re-run on the final tree: `evidence/r2-final-check.log` (Needs you and card questions, 44 tests, 0 failures).

### Gates on the final tree

| Gate | Result |
| --- | --- |
| Focused: card questions, Needs you, card snooze, peek, card-question queue, message queue, queued notes, queued-note machine, session status monitor (rule cards), session report | 214 tests, 0 failures, `evidence/r2-focused.log` |
| Full suite | 2296 tests, 5 properties, 27 failures, `evidence/r2-full.log` |
| Compared with main's 27 known failures (`/private/tmp/main-health/a.txt`) | `comm -3` is empty, `evidence/r2-full.comm`. The quiet-pane flake did not fail in this run. |
| `mix format --check-formatted`, `git diff --check` | Clean |
| `mix precommit` | Stops at the existing `operator_path: 1` hygiene finding, the same as the base. `evidence/r2-precommit.log` |

### Uncommitted changes

Both are on top of `e00305d`:
- `lib/foreman_web/components/open_card.ex` (removes one line, the Ask `:if`)
- `test/foreman_web/live/needs_you_live_test.exs` (adds queue delivery checks to the hook and report card test)

Nothing else in the worktree is changed. No commits or pushes.

## Try it

**URL:** http://localhost:4822/needs-you

**PIDs (left running):**
- **1331**: the preview BEAM (`mix run --no-start /private/tmp/ask-waits/try-it-server.exs`), PID file `/private/tmp/ask-waits/try-it-server.pid`.
- **91595**: the scratch Claude Code client in `tmux -L ask-waits-scratch`, pane `%0`.

**Setup:**
- `PORT=4822`, database `foreman_ask_waits_preview` (migrated, `evidence/r2-preview-migrate.log`), `FOREMAN_CONFIG_DIR=/private/tmp/ask-waits/config`, both tmux sockets set to `ask-waits-scratch`, and `FOREMAN_SESSION=try-it-fm-jsa.4`. `claude` and `pi` stubs are first on PATH for the board.
- The server script checks the database name and both sockets at startup and stops if any is wrong.
- `PREVIEW` is unset, so the real queue can type, but only into the scratch socket. The board's own worker children stay off (`runtime_enabled: false`). The script runs only two tasks: the queue every 500 ms, and the real screen-status observer for pane `%0` every 300 ms.
- The scratch Claude starts through `evidence/start-client.sh`, with its own config directory. A `foreman` stub on its PATH refuses commands, so it cannot reach the live board. Its system prompt tells it to answer card questions in chat without tools. The OAuth token file used to start it has been deleted.
- Health check: `evidence/r2-try-it-health.log`, which shows HTTP 200, the database name, each card's stored state, and the live session as idle.

**Cards, one per state** (open `http://localhost:4822/needs-you?card=<id>`):

| State | Card id | What it shows |
| --- | --- | --- |
| Waiting, with Cancel | `a4000000-0000-4000-8000-000000000001` | "Waiting to send: Ask sample 1 is working." and Cancel. Cancel puts "Why this option?" back in the box. |
| Sent, started | `…000000000002` | The question in the thread, no result line |
| Sent, not started | `…000000000003` | "Sent. Ask sample 3 did not start to work on it." and Focus terminal |
| Not entered | `…000000000004` | The red "Not sent: …prompt had other text…" line and Focus terminal |
| Session ended | `…000000000005` | The ended-session copy and the copy field |
| Closed, answered first | `…000000000006` | Under Recent outcomes, its thread says "Not sent: the card was answered first." |
| Real idle Claude | `…000000000007` | Asked by "Ask live Claude". Type a question and press Ask. It goes through the real queue to the scratch Claude, and then shows in the thread. |

Cards 1 to 6 are seeded queue rows; only card 7 types into a real pane. To see Claude's reply, run `tmux -L ask-waits-scratch attach -t try-it`. Detach with Ctrl-b d, and do not press Ctrl-c in that pane.

**Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/walkthrough.json` (8 steps). It opens each card and checks its line, presses Cancel on the waiting card and checks the text is back in the box, opens Recent outcomes for the closed card, and sends a real question on card 7.
- Seed: `bash /private/tmp/ask-waits/reset-try-it.sh`, also copied to `evidence/`. It sets card 1's question back to waiting, so Cancel can run again. Run it before each replay.
- I ran the seed after the recording, so card 1 is waiting again now.

**Record result:**
- The first recording failed at step 2. Its check used `:has-text` on the text box, and a textarea's typed value is not text content. Video of that failed run: `evidence/try-it/page@76a7b2e225d4e7eb7f789c7c5596b37c.webm`, log `evidence/r2-walkthrough.log`.
- I changed that check to `:not(:placeholder-shown)`. `evidence/r2-cancel-browser.log` checks the exact restored value, "Why this option?".
- Final run: **exit 0, all 8 checks passed**, `evidence/r2-walkthrough-final.log`.
- **Video:** `evidence/try-it/page@656114a9495542f93429f48ddc7866c8.webm` (18 s).
- I looked at frames from the video: `evidence/try-it/cancel-frame.png` (text back in the box, waiting line gone) and `frame-01` to `frame-04.png` (waiting, not started, session ended, the real question in the thread).
- The real send during the recording is in `evidence/r2-live-delivery.log` (card 7 reached `sent_started`) and `evidence/r2-live-pane.txt` (Claude received the tagged question and replied "The scratch question arrived.").

**How to stop:**
```sh
kill 1331     # the preview BEAM; check first with: ps -p 1331 -o command=
kill 91595    # the scratch Claude; the ask-waits-scratch tmux server then exits
```
Stop both by PID only. The scratch database `foreman_ask_waits_preview` and `/private/tmp/ask-waits` stay for inspection.

### Lesson

I hid Ask on every `session_waiting` card, but main limits that to rule-made cards. A comment in the old code said "rule-made session-waiting card has no Ask", and I widened it to the whole kind. The check is main's own LiveView test at `needs_you_live_test.exs:123`, which now also checks queue delivery. Because this is a test in the repo, no hook or prose rule is proposed. I have not filed a lesson ticket, because build sessions must not create tickets. For the coordinator to file: `check: repo test, test/foreman_web/live/needs_you_live_test.exs:123; blocks: :if={@request.kind != "session_waiting"} on #card-ask; passes: rule-made card still has no #card-ask`.

## Try it on 1ef5c73

I restarted the preview from this worktree at HEAD `1ef5c731bc680c2b09777403160c8cccb5652e9c`, with no uncommitted changes. The settings are the same as round 2: `PORT=4822`, database `foreman_ask_waits_preview` (migrated), both tmux sockets `ask-waits-scratch`, scratch config, and `FOREMAN_SESSION=try-it-fm-jsa.4`. The startup script still stops if the database or either socket name is wrong.

- **Old preview:** PID 1331, started Thu Dec 3 17:33:57. I stopped it by PID and confirmed it had exited.
- **New preview PID: 65852**, started **Fri Dec 4 11:06:47 2026**. PID file: `/private/tmp/ask-waits/try-it-server.pid`. Log: `evidence/r3-try-it-server.log`.
- **Scratch Claude:** PID 91595 is unchanged and still running in `tmux -L ask-waits-scratch`, pane `%0`.
- **URL:** http://localhost:4822/needs-you

**Seed.** I ran `bash /private/tmp/ask-waits/reset-try-it.sh` before the recording. It updated 0 rows, because card 1 was already waiting. I ran it again after the recording, and it updated 1 row, so card 1 is waiting again for Ryan. I added one more card with `evidence/hook-card-seed.exs`.

**Hook card.** `a4000000-0000-4000-8000-000000000008` is a hook-made `session_waiting` card: permission, Bash, with no `source` fact. It is asked by "Ask live Claude".
- `evidence/r3-hook-check.log` passes: the card shows `#card-text`, `#card-ask` and `#card-wrong-question`, and no rule-dialog box.
- Screenshot: `evidence/r3-hook-card.png`. I looked at it: the card shows the note box, Open session, Ask, Wrong question and Withdraw.
- Ask on this card goes to the real scratch Claude.

**Walkthrough.** I recorded the same 8 steps against http://localhost:4822. Result: **exit 0, all checks passed**, log `evidence/r3-walkthrough.log`.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/evidence/try-it-1ef5c73/page@06fe390042aac6bc36beb1d86463da98.webm`
- Step 8 sent a second real question on card 7. It reached `sent_started` (`evidence/r3-live-delivery.log`, row 8), and Claude replied in the scratch pane (`evidence/r3-live-pane.txt`).

**How to stop:**
```sh
kill 65852    # preview; check first with: ps -p 65852 -o command=
kill 91595    # scratch Claude; the ask-waits-scratch tmux server then exits
```

No code was changed or committed in this round.
