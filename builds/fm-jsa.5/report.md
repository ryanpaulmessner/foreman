# fm-jsa.5 report: Send message on the session page waits and sends

The work is in `/Users/ryanmessner/dev/foreman-worktrees/send-waits`, branch `feat/send-waits`, and is uncommitted on top of `fe9f730`. I made no commits, pushes or ticket changes, did not touch the live board or `foreman_dev`, and sent no keys to Ryan's tmux servers. Evidence paths below are relative to `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/`. Code paths are relative to the worktree.

## What changed

- **Send is on for every live session.** `Foreman.SessionLifecycle` allows `message` from `:live`, and its effect is now `queue: :message` (it was `send: :message`). The old off reasons are gone ("The agent is working…", "Use Continue…", "Answer the permission prompt…"). Send is off only when the pane is closed or tmux does not answer. The regenerated doc is `docs/machines/session_lifecycle.md`.
- **New `Foreman.SessionMessages`** (`lib/foreman/session_messages.ex`):
  - `send/3` runs `AgentSessions.fire(row, :message)` and `QueuedNotes.enqueue/6` in one transaction. It stores kind `message`, no sender, no tag, the text as typed in `question_text`, and no hold time.
  - The lifecycle's row lock lasts until commit, so the "one waiting message per session" check (`waiting` or `typing`) cannot race.
  - `cancel/2` withdraws only a `message` row of that session and returns the text. `latest/1` returns the newest message for the page.
- **`SessionControls.run(:message)`** checks the text and the pane, then calls `SessionMessages.send`. It types nothing. All typing stays in `QueuedNotes.run/1`, which calls `SessionTmux.type_source`, which calls `PaneTyper`. I added no new way to type.
- **New page machine `Foreman.SessionMessageBox`** (`lib/foreman/session_message_box.ex`, doc in `docs/machines/session_message_box.md`):
  - States: `empty`, `waiting`, `sent` and `result`. They come from the newest stored message (`observed`).
  - `send` is accepted unless a message waits. `cancel` works only while one waits, and its `restore` effect puts the text back. `timer` asks the page to look again when the 10 s "Sent" window ends.
- **`ForemanWeb.SessionLive`:**
  - After Send, the box empties and the line under it shows the stored state.
  - Waiting: "Waiting to send: <session> is working." with Cancel. The input and Send are disabled.
  - Sent: "Sent just now." (the shared time format, full time on hover) for 10 s, then nothing.
  - Result: the card's own lines for "sent, not started", "not entered", "failed while typing" and "session ended", with Focus terminal or the copy field.
  - Cancel puts the text back in a fresh input. A refused Send shows "Could not send to <name>: a message already waits. Nothing changed."
- **`ForemanWeb.CardQuestionLine`** is shared, not copied. New attrs `base`, `key` and `copy` set the element ids and the copy-field value. The card's ids and copy are unchanged.

**Permission dialog or a rule-made wait.** The panel keeps today's text: "It waits for a permission answer in the terminal." or "It shows a permission dialog. / It asks a question with options. Answer it in the terminal. The board does not type this answer." Send is on there, and the message waits. The queue types nothing while the state is `waiting.permission` or `waiting.usage_limit`. A rule-made question with options is `waiting.question`, but its screen cannot be read as an empty box, so the queue still types nothing. The message is typed after the dialog is answered and the agent is idle with an empty box. Proof: `test/foreman/session_message_queue_test.exs:67` and `test/foreman/guarded_delivery_test.exs:244`.

## Acceptance evidence

| Acceptance line | Evidence |
| --- | --- |
| Send on a working session shows the waiting line; the text is typed when the session is idle with an empty box | Queue: `test/foreman/session_message_queue_test.exs:35` (typed once), `:56` (a draft holds it), `:67` (permission: no key). Real typer with a dialog screen, then an empty box: `test/foreman/guarded_delivery_test.exs:244`. Page: `test/foreman_web/live/session_message_live_test.exs:102` (waiting, box off, kept after reload) and `:128` (queue types once, then "Sent just now."). Real scratch tmux pane: `test/foreman/session_controls_test.exs:367`. Real Claude: `evidence/live-delivery-2.log`, `evidence/live-pane-2.txt`, and the walkthrough step 7. |
| Cancel removes the waiting line and puts the text back in the box | `test/foreman/session_message_queue_test.exs:75` (nothing typed after Cancel), `:86` (another session's note is refused). Page: `test/foreman_web/live/session_message_live_test.exs:151`. Browser: walkthrough step 2 checks `input[value='Check the build and report.']`. |
| One LiveView test per state | Empty `session_message_live_test.exs:85` (plus permission `:94`). Waiting `:102`. Sent `:167` (the 10 s timer is set, then the line clears) and `:189` (entered). Sent, not started `:195`. Not entered `:212`. Session ended `:226`. One waiting at a time `:253`. |
| `verify ui` at 1440 and 820, light and dark, before and after | See below. I also captured 390x844. |
| One waiting message per session (brief seam) | `test/foreman/session_message_queue_test.exs:93`, the machine at `test/foreman/session_message_box_test.exs:39`, and the page at `session_message_live_test.exs:253`. |
| Session ending closes the message as "session ended" | `test/foreman/session_message_queue_test.exs:103`; page `session_message_live_test.exs:226`. |

Failing-first logs: `evidence/red-queue.log` (10 of 10 failed: no `SessionMessages`) and `evidence/red-live.log` (9 of 11 failed). The two "empty" tests passed at red because the lifecycle change was already in. They fail on the base, where Send is hidden for a working session (see the base screenshot). I wrote the `SessionMessageBox` row tests after the machine, during the Standards fix, so they have no red log.

## Screenshots

All captures were made with `verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>` against the preview. Every page is `clean`, with no console, page, network or LiveView errors and no layout findings. Each result.json records the theme it rendered.

- **Before (base `fe9f730`, captured before any code change):** `evidence/before-{1440x900,820x1180,390x844}-{light,dark}/`, with review sheets `evidence/before-*-review.png`. Pages 01 to 07 are the same seven sessions as after. On the base, the working session has no box: "Send message (The agent is working. A message now interrupts it.)".
- **After (final code):** `evidence/final-{1440x900,820x1180,390x844}-{light,dark}/` show empty, waiting, not started, not entered, session ended and permission. `evidence/final-sent-*/` shows "Sent just now.", taken right after a reset. Review sheets are `evidence/final-*-review.png`, in the order empty, waiting, sent, not started, not entered, ended, permission.
- I looked at all six final sheets and at single images of waiting, sent and ended at 1440 light. Lines wrap cleanly at 390, and the disabled box and Send read as off in both themes.
- Warnings: `#session-message-send` contrast is 4.35:1 in light, on the waiting page only, where the button is disabled. Disabled controls are exempt, and the card's disabled Ask has the same warning. `#session-state-label` at 4.39:1 is also in the base.
- `evidence/after-*` are earlier captures from before the Standards refactor. The final captures replace them.
- `verify css-tokens --base fe9f730` is clean: 11 tokens, 0 dynamic tokens skipped (`evidence/css-tokens.log`).

## Real Claude check

- A scratch Claude Code 2.1.336 runs in `tmux -L send-waits-scratch`, session `try-it`, pane `%7`. It has its own `CLAUDE_CONFIG_DIR=/private/tmp/send-waits/claude-config` and a refusing `foreman` stub on PATH.
- Ryan chose "Log in" on card `5cb849f2`. I then picked the subscription option in the pane, and the browser login finished.
- I accepted the workspace trust prompt for `/private/tmp/send-waits/claude-work` and typed two warm-up lines by hand in that scratch pane. The window was resized to 160x24.
- The preview's real status observer (300 ms) and queue loop (500 ms) drive it.
- Result: two Send messages went from the page through the real queue into the pane. Each was typed once and reached `sent_started`, and Claude replied "The session page message arrived." (`evidence/live-delivery-1.log`, `evidence/live-delivery-2.log`, `evidence/live-pane-2.txt`).

## Try it

- **URL:** http://localhost:4826/sessions (the session pages are listed below).
- **PIDs, left running:**
  - **58366**: the preview BEAM (`mix run --no-start /private/tmp/send-waits/try-it-server.exs`), started Fri Dec 4 12:16:29 2026. PID file: `/private/tmp/send-waits/preview.pid`.
  - **86304**: the `tmux -L send-waits-scratch` server, started Fri Dec 4 11:44:37 2026. It holds sleep panes `%0`–`%6` for the seeded rows and the Claude pane `%7`.
  - **34187**: the scratch Claude in `%7`, started Fri Dec 4 11:54:30 2026.
  - Stopped by PID: the base preview 88987 (11:45:15) and the first after-preview 53296 (11:58:43). The `foreman wait` 36175 has exited.
- **Database:** `foreman_send_waits_preview`. Config: `FOREMAN_CONFIG_DIR=/private/tmp/send-waits/config`. Both tmux sockets are `send-waits-scratch`. `claude` and `pi` stubs are first on PATH for the board, `FOREMAN_ROLE=web` and `runtime_enabled: false`. The script runs only the queue (`SEND_QUEUE=1`) and the status observer for `%7`. It stops if the database or either socket is wrong. Env: `evidence/preview-env.sh`.
- **Seed:** `bash /private/tmp/send-waits/reset-try-it.sh` resets the five seeded message states (copy: `evidence/reset-try-it.sh`). The first seeding used `evidence/seed.exs` and `evidence/live-seed.exs`. I ran the reset after the last capture, so the states are fresh now.
- **Sessions:**

  | Session | Page | What it shows |
  | --- | --- | --- |
  | send-empty | `/sessions/040a8eb3-4345-41df-b6e2-a4295604438f` | Idle, empty box |
  | send-waiting | `/sessions/be446e14-1be8-4f68-aaa0-d87f761cca0e` | Working; waiting line with Cancel |
  | send-sent | `/sessions/c37dbe75-7a22-4b9c-97e3-b9f2ec035c08` | "Sent just now." for 10 s after a reset |
  | send-not-started | `/sessions/05c320a9-d5dc-4a08-99f0-8bdf30af43fd` | Sent, not started |
  | send-not-entered | `/sessions/2d1ca926-4160-44e9-8b8c-6c3c5431388b` | Not entered |
  | send-ended | `/sessions/0a316d62-0f5d-4cf5-be61-8e7bea729be6` | Session ended, with the copy field |
  | send-permission | `/sessions/315978a3-ebea-416d-abf8-73f76e24c09a` | Permission dialog; Send is on and a message would wait |
  | send-live-claude | `/sessions/626484f3-f7cf-4f8d-9692-141ecc61f817` | The real Claude. Send types into it through the queue. |

  To watch Claude, run `tmux -L send-waits-scratch attach -t try-it` and detach with Ctrl-b d. Do not press Ctrl-c there.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/walkthrough.json`, 7 steps:
  1. The waiting line, with the box off.
  2. Cancel puts the text back.
  3. Send again while the session works, and it waits again.
  4. Not started.
  5. Not entered.
  6. Ended, with the copy field.
  7. A real Send to Claude, then "Sent just now.".
- **Record result:** exit 0, all 7 checks passed (`evidence/walkthrough-record.log`).
  - An earlier run failed at step 6: a strict-mode selector matched three copy-field elements. The selector now names the `-value` input.
  - Another earlier run failed at step 7 because of the prompt-reader issue below.
- **Video:** `evidence/try-it/page@910a1655ae50cbbabaa0feb795c4a0ec.webm` (16.6 s). I looked at the frames in `evidence/try-it/frames-review.png`.
- **How to stop:**
  ```sh
  kill 58366   # preview; check first: ps -p 58366 -o command=
  kill 34187   # scratch Claude
  kill 86304   # the send-waits-scratch tmux server (its sleep panes go with it)
  ```

## Review (Standards, then Spec, then Risk; details in `evidence/review.md`)

- **Standards:**
  - Fixed one Important finding: the page's derived message states and the 10 s change were outside a machine. They are now `Foreman.SessionMessageBox`.
  - Fixed three Minor findings: the self-message in `SessionMessages.send`, a public helper with no caller, and a misplaced helper.
  - Open, Minor: `CardQuestionLine` is now a narrow name. I did not rename it, so shared files stay small.
- **Spec:**
  - Nothing is missing.
  - Open for Ryan: the "same copy as on the card" lines say "question" and "The session that asked has ended". On the session page these read oddly for a Send message. I kept them as the spec and brief say.
  - The waiting copy says "is working" even when the session is idle (until the next queue tick, ≤3 s) or at a permission dialog. This is the spec's one waiting copy.
- **Risk:**
  - Nothing is open in this diff. Send no longer types. The queue's idle and empty-box checks, the per-pane lock and the read-back before Enter gate all keystrokes, and each message is typed once. Proofs are cited above.
  - Two outside risks are listed below.

## Other open items (new work for the coordinator; I created no tickets)

1. **The prompt reader cannot read a fresh Claude 2.1.336 screen.**
   - The startup notice "Auto mode is now Claude Code's default permission mode." has an OSC 8 hyperlink (`\e]8;…`). `PromptBox.Ansi.decode/1` refuses any non-SGR escape, so `PromptBox.read("claude", …)` returns `cannot_read` while the notice is on screen.
   - The "Try …" placeholder also draws its first letter in reverse video (the cursor) rather than dim. That would fail the typed and suggestion check.
   - Effect: a Send or Ask to a just-started Claude waits until the notice scrolls off. It is safe (no keys) but looks stuck.
   - Evidence: `evidence/live-screen.txt`, `evidence/debug-ready.exs`, `evidence/live-delivery-1.log`. Suggested fix: strip OSC 8 sequences in the decoder, and treat a reverse-video first grapheme in the placeholder as the cursor. The fixture `claude-placeholder-ansi.txt` has neither.
2. **"Sent, started" right after Enter.** The live note reached `sent_started` 2 ms after Enter. The board's own typing probably counted as a start. This is the known status issue in safe-send decision 2, owned by the status work.
3. **Monitor tick delay.** A Send to an idle session shows "Waiting to send… is working." for up to one monitor tick (3 s) before it is typed. Card Ask does the same. A kick of `QueuedNoteMonitor` after enqueue would remove the delay, but only if the web and worker roles share a node.

## Final gates

All runs used `MIX_TEST_PARTITION=send-waits`, `TMPDIR=/private/tmp/send-waits/`, PATH without Pi shims, and `--max-cases 4`. The checkout has no `.tool-versions`; OTP is 29.

| Gate | Result |
| --- | --- |
| Base full suite, before any change | 2330 tests, 5 properties, 27 failures (`evidence/base-tests.log`). Same set as `/private/tmp/main-health/a.txt`. |
| Final full suite | 2358 tests, 5 properties, 27 failures (`evidence/full-final2.log`) |
| Failure-name comparison | `comm -3` against the base: empty (`evidence/full-final2.comm`). Against main's list: empty (`evidence/full-final2-main.comm`). |
| Touched suites (14 files: session message queue, box, live; guarded delivery; session controls and live; lifecycle; card questions; card question queue; Needs you; queued notes and note; fsm docs; session live) | 259 tests, 0 failures (`evidence/final-focused.log`) |
| `compile --warnings-as-errors`, `format --check-formatted`, `git diff --check` | Exit 0 (`evidence/final-gates.log`) |
| Python tests (`test/scripts`) | 24 tests, OK (`evidence/gates.log`) |
| `mix precommit --max-cases 4` | Stops at the existing hygiene finding `operator_path: 1` in `tickets/fm-4sj.md`. The base scan finds the same at `fe9f730` (`evidence/base-hygiene.log`, `evidence/work-hygiene.log`). The steps after it are run separately above. |
| `verify css-tokens` | Clean |

This is not an all-green repository gate: the 27 failures and the hygiene finding were there before this work, and the failure sets match exactly.

## Changed files (uncommitted)

- Modified: `lib/foreman/session_lifecycle.ex`, `lib/foreman/session_controls.ex`, `lib/foreman_web/live/session_live.ex`, `lib/foreman_web/components/card_question_line.ex`, `docs/machines/session_lifecycle.md`, `test/foreman/session_lifecycle_test.exs`, `test/foreman/session_controls_test.exs`, `test/foreman/guarded_delivery_test.exs`, `test/foreman_web/live/session_controls_live_test.exs`
- New: `lib/foreman/session_messages.ex`, `lib/foreman/session_message_box.ex`, `docs/machines/session_message_box.md`, `test/foreman/session_message_queue_test.exs`, `test/foreman/session_message_box_test.exs`, `test/foreman_web/live/session_message_live_test.exs`
- No migration.

## Round 2

Base: `0dde45e` (round 1, committed by the coordinator).

### Merge of feat/done-mark 46b4bd6

- **Commit:** `69533bf`, "Merge commit '46b4bd6…' into feat/send-waits". It contains only the merge.
- **The conflict:** the only conflicted file was `lib/foreman_web/live/session_live.ex`. Both sides added a `handle_info/2` clause in the same place, and I kept both: this branch's `:message_line` (the 10 s Sent timer) and done-mark's `{:seen_dwell, token}`. Git merged everything else in the file cleanly.
- **Check:** `git diff 46b4bd6 -- lib/foreman_web/live/session_live.ex` shows only this branch's Send message changes.
- **Before committing**, I migrated the test database (the three new migrations) and ran the touched suites of both sides: 424 tests, 0 failures (`evidence/r2-merge-focused.log`).

### Copy fix (uncommitted, as asked)

- **New attr:** `ForemanWeb.CardQuestionLine.line/1` has a new attr, `subject` (`:question`, the default, or `:message`). The session page passes `subject={:message}`.
- **The card is unchanged:** it keeps its copy and its tests. `card_questions_test.exs` and `needs_you_live_test.exs` pass without edits.
- **Session page copy now reads:**
  - "Not sent: <session>'s prompt had other text. The message is in its prompt box without Enter."
  - "The session has ended, so the board cannot send this message. Copy it and paste it in the agent's chat."
  - "The message may not have been sent. The board stopped while typing it."
- **One more change:** the copy field's label on the session page is "Message to copy". The card keeps "Question to copy".
- **Tests:** in `test/foreman_web/live/session_message_live_test.exs`, I updated the not-entered and ended tests and added a failed-while-typing test.
  - Red: 3 of 12 failed (`evidence/r2-red-copy.log`).
  - Green: 56 tests, 0 failures, with the card and Needs you suites (`evidence/r2-green-copy.log`).
- **Uncommitted files:**
  - `lib/foreman_web/components/card_question_line.ex`
  - `lib/foreman_web/live/session_live.ex`
  - `test/foreman_web/live/session_message_live_test.exs`
- **Specs:** none edited.

### Gates on the final tree

| Gate | Result |
| --- | --- |
| Touched suites of both sides: done-mark's changed tests, plus this branch's 14 files, plus sessions live | 425 tests, 0 failures (`evidence/r2-focused.log`) |
| Full suite | 2413 tests, 5 properties, 27 failures (`evidence/r2-full.log`) |
| Compared with `/private/tmp/main-health/a.txt` | `comm -3` is empty (`evidence/r2-full.comm`) |
| `compile --warnings-as-errors`, `format --check-formatted` | Clean |

### Preview, walkthrough, screenshots

- **Preview database:** I migrated `foreman_send_waits_preview` and it ran the three done-mark migrations: 20261203202852, 20261203210242 and 20261203213552 (`evidence/r2-preview-migrate.log`). I rebuilt the assets.
- **Preview restart:** I stopped the old preview, **PID 58366** (started 12:16:29), by PID. The new **PID 72696** started **Fri Dec 4 12:38:28 2026**. It runs from the final tree (merge plus the copy fix) on PORT=4826, with the same settings and the same `try-it-server.exs`. PID file: `/private/tmp/send-waits/preview.pid`.
- **Still running from round 1:** the `send-waits-scratch` tmux server, **PID 86304** (started Fri Dec 4 11:44:37 2026), and the scratch Claude, **PID 34187** (started Fri Dec 4 11:54:30 2026).
- **Seed:** I ran `bash /private/tmp/send-waits/reset-try-it.sh` before the recording and again after it. All seeded states are fresh now.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/walkthrough.json`. Its "see" text for steps 5 and 6 now has the message copy.
  - **Record result:** exit 0, all 7 checks passed (`evidence/r2-walkthrough-record.log`).
  - **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/evidence/try-it-r2/page@872dde1e381857d9b48224a757647e23.webm` (16.8 s). Frames: `evidence/try-it-r2/frames-review.png`.
  - **The real Send in step 7:** it reached `sent_started` and was typed once (`evidence/r2-live-delivery.log`, note 102). Claude replied (`evidence/r2-live-pane.txt`).
- **Screenshots:** not-entered and ended, at 1440x900, 820x1180 and 390x844, light and dark, are in `evidence/r2-{1440x900,820x1180,390x844}-{light,dark}/`.
  - Every page is clean. The only warning is `#session-state-label`, which the base also has.
  - I looked at all of them through `evidence/r2-1440x900-review.png`, `r2-820x1180-review.png` and `r2-390x844-review.png`, plus single images at 1440. The new copy shows and wraps cleanly at 390.

### New finding: the scratch Claude now has a suggestion in its box

After the reply in step 7, Claude 2.1.336 showed its next-prompt suggestion in the box: the dim text "Reply with one short line…", with the cursor on the first letter in reverse video. This is open item 1 from round 1, and it happens after a normal reply, not only at startup. `PromptBox.read/2` returns `cannot_read`, so a new Send to `send-live-claude` will wait, typing nothing, until the suggestion goes away. The suggestion goes away when someone types in the pane or Claude's screen changes.

This fails closed (no keys are sent), but in practice it can hold messages to Claude for a long time. I raise the priority of that new work item (prompt reader: treat a reverse-video first grapheme followed by dim text as a suggestion, and strip OSC 8). I did not change the shared reader here.

### How to stop

```sh
kill 72696   # preview; check first: ps -p 72696 -o command=
kill 34187   # scratch Claude
kill 86304   # send-waits-scratch tmux server
```
