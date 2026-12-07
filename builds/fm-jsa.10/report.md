# fm-jsa.10: a waiting line for a draft in the prompt

Worktree `/Users/ryanmessner/dev/foreman-worktrees/draft-line`, branch `fix/waiting-draft-line`, base `b6d0fc9ca92576f96b789ef91b9beff1ed319540`. Nothing is committed.

## What changed

The card and the session page now say why a message waits:
- "Waiting to send: <session> has text in its prompt." when the session is idle and the queue found text in its prompt.
- "Waiting to send: <session> is working." in every other case, as before. That includes a session that works, a message that no check has seen yet, rows from before this change, and a target at a permission dialog or a usage limit.

How it works:
- **The fact (`lib/foreman/queued_notes.ex:258-286`).** The queue check already reads the prompt of an idle target before it claims a message. When that read fails, the check now saves the time on the message row, `prompt_text_at`. It saves it once for each idle spell of the target, so a draft that stays adds no write per tick. It writes only the `queued_notes` row, never the session row.
- **The machine (`lib/foreman/queued_note.ex:36, 96-99`).** The save goes through the declared machine: new event `prompt_text`, `waiting -> waiting / save(prompt_text)`, ignored in every other state. The doc is regenerated in `docs/machines/queued_note.md`.
- **The column (`priv/repo/migrations/20261207213429_add_prompt_text_at_to_queued_notes.exs`).** Nullable, no default, reversible (`change` with `alter add`). The old code keeps working while the migration runs: it selects and inserts its own fields, and null reads as the working line. The schema field is `lib/foreman/queued_notes/note.ex:24-25`.
- **The reason (`QueuedNotes.hold_reason/1`, `lib/foreman/queued_notes.ex:74-89`).** It returns `:prompt_text` only when the message is waiting, the target is idle (`idle` or `waiting.question`), and the saved time is not older than the target's `state_at`. In every other case it returns `:working`. So when the target starts to work, the line changes at once, with no queue write. When the target is idle again, the next check (3 s at most) saves the fact again if the draft is still there.
- **The line (`lib/foreman_web/components/card_question_line.ex:42-46`).** One component prints the waiting line for both the card and the session page (`open_card.ex:716` and `session_live.ex:1103`).
- **Card refresh (`QueuedNotes.question_versions/1`, `lib/foreman/queued_notes.ex:123-133`).** Needs you re-renders a card only when its version changes. The version now includes the reason, so the card follows when the line changes. Without this, the card kept the old line: the first card test failed while the database already held the right fact.

Where the waiting line shows, and what I changed:
- **Card on Needs you and Send message on the session page:** both changed. They are the only places that print "Waiting to send: <session> is working." (`grep -rn "is working" lib`).
- **The CLI:** `foreman send` prints only end states and never the held state (`lib/foreman/send_cli.ex:139-170`), so it has nothing to change.
- **Not changed:** the note-to-all result row on the Sessions page, "Waiting to send (working)" (`lib/foreman_web/live/sessions_live.ex:427`). See "Open".
- **Not changed:** the answer-note line, "The note to X waits until its prompt is idle." (`note_line.ex:30-35`). It is already true for both cases.

Files: `lib/foreman/queued_note.ex`, `lib/foreman/queued_notes.ex`, `lib/foreman/queued_notes/note.ex`, `lib/foreman_web/components/card_question_line.ex`, the migration, `docs/machines/queued_note.md`. Tests: new `test/foreman/queue_hold_reason_test.exs`, plus one test each in `test/foreman_web/live/card_questions_test.exs` and `test/foreman_web/live/session_message_live_test.exs`.

## Evidence

### Acceptance lines (`tickets/fm-jsa.10.md`)

| Acceptance | Evidence |
|---|---|
| Ryan chose the line for the draft case on a card | Card b487ab6f, answered 2026-12-07 (ticket note). The line is copied exactly: `card_question_line.ex:43`. |
| The card shows the draft line when the hold comes from a draft, and the working line only when the session works | `test/foreman_web/live/card_questions_test.exs:52`. An idle session with a draft (stub `ready` fails) shows the draft line and Cancel, never "is working". The session then works, and the line becomes "build is working.". `card_questions_test.exs:30` still shows the working line for a working session. Preview: `evidence/screens/card-draft-*.png` and `card-working-*.png`. |
| The session page does the same | `test/foreman_web/live/session_message_live_test.exs:128`: draft line, also after a reload, then the working line. `session_message_live_test.exs:102` keeps the working line for a working session. Preview: `evidence/screens/session-draft-*.png` and `session-working-*.png`. |

### Queue seams (`test/foreman/queue_hold_reason_test.exs`)

- `:39`: a held message with a working target gives `:working`.
- `:47`: a held message with an idle target that has text in its prompt gives `:prompt_text`.
- `:55`: a message that no check has seen, or a row from before the column, gives `:working`.
- `:60`: the reason follows the target. Draft, then the target works (working, with no queue run needed), then idle with a draft again (draft after the next check), then an empty box, and the message is typed.
- `:88`: a draft that stays is saved once over three checks (one notify, same `updated_at`), and the session row does not change.
- `:106`: a permission dialog keeps `:working`. `:114`: `waiting.question` with a draft gives `:prompt_text`.
- `:122`: the machine records `prompt_text` only in `waiting` and never moves the message.

**Red first:** with the old component, both LiveView tests fail (`evidence/red-views.log`: 29 tests, 2 failures). The first card test also failed before the `question_versions` change (the card did not re-render). The queue tests could not compile before `hold_reason/1` existed.

### Preview (real queue against stub panes)

`evidence/preview-db.txt`, read about 10 minutes after the last reset:
- Notes 1 and 2 (lead, idle) have `prompt_text_at` 1 s after lead's `state_at`, and `updated_at` equal to it. The queue checked every 3 s for 10 minutes and wrote nothing more.
- Notes 3 and 4 (dl-build, working) have no fact.

### Screenshots

All headless, with `verify ui --viewport <w>x<h> --local-storage phx:theme=<t> --wait-for <line> --expect <line>`. All 24 runs exit 0, clean (`evidence/screens.log`, script `evidence/screens.sh`). Files are `evidence/screens/<target>-<width>-<theme>.png`, with each run's log next to it:
- `card-draft-{1440x900,820x1180,390x844}-{light,dark}.png`: "Waiting to send: lead has text in its prompt." with Cancel.
- `card-working-…`: "Waiting to send: dl-build is working." with Cancel.
- `session-draft-…`: under the message box, the draft line for lead.
- `session-working-…`: the working line for dl-build.

I looked at every image, as light and dark pairs in `evidence/pairs/*.png` and `evidence/combo1.png` / `combo2.png`. Each one shows the expected line, and nothing overlaps.

The only warnings are contrast warnings on Ask, Wrong question, Withdraw and the session page's Send. Those controls are not in this diff, and the warnings were there before.

### UX critique (visual lenses, on the screenshots)

- **Hierarchy:** pass. The line is a quiet info line under the answer controls, with the same weight as the working line.
- **Composition:** minor, left open. At 390 px the draft line wraps after "in its", and Cancel sits inline after "prompt." on the second row. The working line at 390 px puts Cancel on its own row. Both are the status line's normal wrap. Fix if wanted: give the status line's action its own row below 480 px.
- **Typography:** pass. Same size and style as the old line.
- **Colour:** pass. Same info treatment in light and dark. The contrast warnings above are not on this line.
- **Information density:** pass. One sentence. The user learns what to do: send or clear the draft.
- **Affordance:** pass. Cancel looks the same as before. Its touch height at 390 px (xs button) is unchanged.
- **Brand consistency:** skipped. The repo has no `mood.md`, `voice.md` or `tokens.md`.

### Walkthrough

- File: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/walkthrough.json`, 4 steps: the draft card, the working card, lead's session page, dl-build's session page.
- `walkthrough check`: valid. `walkthrough record --url http://127.0.0.1:4846` (headless): **exit 0, all checks passed** (`evidence/walkthrough-record.log`).
- Video: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/evidence/walkthrough/page@6f14e757ef1a0053edda46caeb85ef8f.webm`. Frames: `evidence/walkthrough-frames.png`.

## Try it

- **Draft card (lead, idle, text in its prompt):** http://localhost:4846/needs-you?card=58c68492-2a67-412d-b0cd-f99329503870
- **Working card (dl-build, working):** http://localhost:4846/needs-you?card=558f5ae6-6d5c-4db3-bcc4-eaefccc79382
- **Session page, draft line:** http://localhost:4846/sessions/978f47e8-e4d2-4d8e-98f3-dd2b1026820b (lead)
- **Session page, working line:** http://localhost:4846/sessions/6dbe3a4c-9e90-49a2-b28e-90ca7144a4bc (dl-build)

Both cards and both session messages are held and stay held.

**Setup:**
- Database `foreman_draft_line_preview`.
- `PORT=4846`, `FOREMAN_ROLE=web`. With that role there are no worker children: no status monitor, no OS notifications, no queue monitor.
- `FOREMAN_CONFIG_DIR=/private/tmp/draft-line/preview/config`, with `board.os_notifications = false` and one scratch repo `dl` holding ticket `dl-1`.
- Both tmux sockets are `draft-line-scratch`. `PREVIEW` is unset.
- First on PATH: stub `claude` and `pi` (each prints a saved screen and sleeps) and a logging `osascript`. `logs/osascript.log` is empty.
- Env file: `/private/tmp/draft-line/preview/env.sh`. Copies of the env file, server script, reset script and stubs are in `evidence/`.

**Server:** `source /private/tmp/draft-line/preview/env.sh && mix run --no-start --no-halt /private/tmp/draft-line/preview/server.exs`, run from the worktree.
- At startup the script stops if the database, either socket or the role is wrong.
- It seeds once: two sessions, two cards, an Ask on each card and a Send message to each session.
- Then it runs the real `QueuedNotes.run/1` every 3 s, against the scratch socket only.
- Session states are seeded and stay put. lead is idle, and its stub Claude pane shows "❯ Check the reader, not the sender." in the prompt. dl-build works.

**Seed or reset:** `bash /private/tmp/draft-line/preview/reset.sh`. It checks the database name, puts lead back to idle and dl-build back to working, and sets the four messages back to waiting if someone cancelled them. On the next tick the queue saves the draft fact again.

**PIDs (left running):**

| What | PID | Started |
|---|---|---|
| Preview BEAM (`mix run … server.exs`), listening on 127.0.0.1:4846 | 81037 | Mon Dec 7 16:39:50 2026 |
| Scratch tmux server `draft-line-scratch` | 79942 | Mon Dec 7 16:39:24 2026 |
| Stub claude in `lead` pane `%0` (now `sleep`) | 79943 | Mon Dec 7 16:39:24 2026 |
| Stub pi in `dl-build` pane `%1` (now `sleep`) | 79945 | Mon Dec 7 16:39:24 2026 |

Stopped by themselves: the base and final test runs (37016 at 16:29:37; the final runs at 16:45 and 16:49:36).

**How to stop:**

```sh
ps -p 81037 -o pid=,lstart=,command= && kill 81037
tmux -L draft-line-scratch kill-server   # ends 79942, 79943, 79945
```

**Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/walkthrough.json`. Record result: exit 0, all 4 checks passed. Video: `evidence/walkthrough/page@6f14e757ef1a0053edda46caeb85ef8f.webm`.

**Deviation from the fm-jsa.8 setup:** the cards and Asks are seeded inside the server process (`Requests.ask`, `CardMessages.ask`, `SessionMessages.send`), not with the CLI and an agent token. The held state is the same, and it needs no token and no session registration.

## Spec lines to change (`docs/specs/safe-send.md`, UI states; I did not edit the spec)

Card table, row "Waiting to send". Now:
> Info line: "Waiting to send: <session> is working." with Cancel. Cancel puts the text back in the box.

Proposed:
> Info line: "Waiting to send: <session> is working." with Cancel; when the session is idle and its prompt has text, "Waiting to send: <session> has text in its prompt." (Ryan, card b487ab6f, 2026-12-07). Cancel puts the text back in the box.

Session detail table, row "Waiting to send". Now:
> Under the box: "Waiting to send: <session> is working." with Cancel. …

Proposed:
> Under the box: the card's waiting line ("…is working." or "…has text in its prompt.") with Cancel. …

Optional, decision 6 state table: add the row `waiting | the session is idle and the prompt is not empty | waiting (records when)`.

## Review (`evidence/review.md`)

**Standards:** 0 Critical, 0 Important, 2 Minor, kept.
- The fact is written only through the declared machine. `hold_reason/1` reads data and moves nothing.
- Minor: two "why" comments, which I kept.
- Minor: `question_versions/1` now loads rows where it loaded two columns. It runs once per Needs you poll, over a small set.

**Spec:** 0 Critical, 0 Important, 1 Minor open: the note-to-all row (below).
- Without a known reason the working line shows, as the brief asked.
- Permission-dialog and usage-limit targets keep the working line. They are not drafts, and their copy did not change.

**Risk:** 0 confirmed risks.
- Safety fact: the new write touches only the message row, in its own one-row transaction, once per idle spell, and never the session row. So it adds nothing to the known 40P01 deadlock.
  - Level 4: the test at `queue_hold_reason_test.exs:88` asserts one write and an unchanged session row.
  - Level 5: `evidence/preview-db.txt`, where 10 minutes of ticks gave no second write.
- Cleared: migration safety, callers without a preload, the new tuple shape of `question_versions/1`, clocks, and the claim path.
- Low risk: `prompt_ready/2` gives one error for "text in the box" and for "box could not be read". An idle target with an unreadable box now shows the draft line, where before it showed the working line. Neither line was right for that case. Nothing is typed in either case.

I fixed no review finding, because there was no Critical or Important one.

## Open

1. **Copy for the note-to-all result row.** On the Sessions page, the row reads "Waiting to send (working)" for every waiting note to a coordinator, also when a draft holds it (`lib/foreman_web/live/sessions_live.ex:427`). It has its own copy in the spec, and the brief forbids new copy. If Ryan wants it, a matching row would be "Waiting to send (has text in its prompt)". The status is already in the queue: `QueuedNotes.hold_reason/1` on the note, with `coordinator` preloaded in `CoordinatorNote.results/1`. Possible ticket.
2. **Narrow width (minor UX).** At 390 px the draft line wraps and Cancel sits inline on the second row (UX critique, composition).
3. **Status line flake.** `Foreman.LockedReplyTest` "reply keeps its prompt check inside the shared pane lock" failed once in the first final full run: a 5 s `Task.await` on a DB checkout under load. It passed 3 of 3 times alone, and it passed in the second full run. It does not touch this diff.
4. **Preview note.** Right after seeding, asking a card moved both sessions to `waiting.question`, which the queue treats as able to take a message. The queue claimed dl-build's card question once, at 21:40:26 UTC. Pi's identity check refused it before any key, because the stub pane runs `sleep`, so nothing was typed. The scratch pane is the only pane involved. I then set the seeded states (the server script now does this after the asks). One of my psql updates first wrote local time into `state_at`. I corrected it in UTC (`evidence/commands.log`).

## Rules I touched

- `mix ecto.gen.migration` in this worktree asked "Do you want to run this migration?" and got no input, so nothing ran.
- To be sure it had not run against the board, I ran two read-only `psql -X -d foreman_dev -c "select version from schema_migrations where version = 20261207213429"` queries. Both returned no row. I wrote nothing to `foreman_dev`.
- `mix foreman.fsm.docs` with no arguments wrote six untracked docs for machines that have none on the base. I deleted those six files. Only `docs/machines/queued_note.md` changed, from `mix foreman.fsm.docs Foreman.QueuedNote`.
- No tmux command against the default server, `-L foreman` or `-L board`. No visible browser.

## Final gate output

- **Touched suites:** before the last test edit, 587 tests, 4 properties, 0 failures (`evidence/focused.log`). The suites were the queue, card question, guarded, message queue, queued note, note to all, session hooks, message, report, send, status and waiting suites, the FSM suites, `send_cli`, and the LiveView suites for card questions, Needs you, note to all, queued note, session, session message and sessions. After the last edit, `queue_hold_reason_test.exs` gives 8 tests, 0 failures.
- **Base full suite**, before any change: 2673 tests, 6 properties, 27 failures (`evidence/base-test.log`, `base-failures.txt`). `comm -3` against `/private/tmp/main-health/a.txt` is empty.
- **Final full suite:** 2683 tests, 6 properties, 27 failures (`evidence/final-test2.log`, `final-failures2.txt`).
  - `comm -13 base-failures.txt final-failures2.txt` is empty (`evidence/final.comm`).
  - `comm -3` against main's list is empty (`evidence/final-vs-main.comm`).
  - The earlier final run (`final-test.log`) had the one LockedReplyTest flake above.
- **`mix precommit`:** stops at `foreman.hygiene` with `%{operator_path: 1}`. That is the known `tickets/fm-4sj.md` finding; my files have no home path (grep).
- **Other checks:**
  - `compile --warnings-as-errors --force`: clean.
  - `format --check-formatted`: exit 0.
  - `git diff --check`: clean.
  - `python3 -B -m unittest discover -s test/scripts`: OK.
- **OTP:** 29. The repo has no `.tool-versions`.
