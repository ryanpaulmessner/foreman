# fm-jsa.6 report: a note to all coordinators waits 10 minutes and lists results

The work is in `/Users/ryanmessner/dev/foreman-worktrees/note-all`, branch `feat/note-all`. It is uncommitted on top of `a72a5c3`. I made no commits, pushes or ticket changes, did not touch the live board or `foreman_dev`, and sent no keys to Ryan's tmux servers. Evidence paths are relative to `/Users/ryanmessner/dev/foreman/builds/fm-jsa.6/`. Code paths are relative to the worktree.

## What changed

- **One queue message per target.** `Foreman.CoordinatorNote.send/4` (`lib/foreman/coordinator_note.ex:22`) no longer types into panes. For each coordinator and registered session it calls `QueuedNotes.enqueue/6` with kind `note_to_all` and hold `:default`, which is 600 s (`lib/foreman/queued_notes.ex:48`).
  - The sender is stored in `sender_id`, or nil for the board.
  - The sending session is not a target (matched by name).
  - An ended target also gets a row. The queue closes it as `session_ended`, so every target has one message.
  - A second name on a pane that already got the note still gets no row. It is listed in `skipped` with reason `already_delivered`, as before.
- **One immediate check.** After enqueueing, `send/4` runs `QueuedNotes.run(ids: <its notes>)` once. This is the monitor's own check, limited by the new `:ids` option (`lib/foreman/queued_notes.ex:177`). So an idle target is typed, and an ended one is closed, before Send or the CLI returns.
  - All typing still goes through `QueuedNotes.run` → `SessionTmux.type_source` → `PaneTyper`. Nothing new types.
  - Busy targets wait. The 3 s queue monitor types each one when it is idle with an empty box. After 10 min the existing `expired?` guard ends it as `expired`, and nothing is typed after that.
- **New `CoordinatorNote.results/1`** (`lib/foreman/coordinator_note.ex:65`) builds the result list from the note ids. Each target has `name`, `pane`, `session_id`, `note_id`, `state` and `at`.
  - `state` maps the queue state: `waiting`/`typing` → `waiting`; `entered`/`sent_started`/`sent_not_started` → `sent`; `session_ended` → `ended`. Other states keep their own names: `expired`, `not_entered`, `failed_while_typing`, `cancelled`.
  - `delivered`, `waiting` and `skipped` group the same targets.
- **Sessions page** (`lib/foreman_web/live/sessions_live.ex`):
  - After Send, the page patches to `/sessions?note=<ids>` and shows `#note-results`: the heading "Note to all coordinators", the note text, and one row per target.
  - Each row has a `bb-session-dot` in the row's colour, the name, and the spec's words: "Sent", "Waiting to send (working)", "Not sent: still busy after 10 min", "Not sent: ended".
  - "Sent" and the expired row also show the time in the shared format (`TicketDetail.timestamp`, full time on hover).
  - The list reloads on every board event, so a waiting row turns "Sent" or "Not sent: still busy after 10 min" with no reload. The ids in the address keep the list over a reload, and they let `verify ui` load it.
  - With no targets, the page says "No coordinators to send to."
  - The old "Sent to N coordinators." line and the skipped lines are gone.
- **CLI:** the help line for `--all-coordinators` now says the note is queued, waits up to 10 min, and that the output lists each target's state. `docs/sessions/bb-cli.md` is regenerated with `mix foreman.cli.docs`.
- No migration and no machine change. `Foreman.QueuedNote` already had the kind, the hold and every end state from fm-jsa.3. The page state is read from that machine's stored states, and the page decides no transitions.

### CLI output: old and new shape

`delivered` and `skipped` keep their keys and their item shape. `targets` and `waiting` are new.

```text
old: {"delivered": [{"name","pane"}], "skipped": [{"name","pane","reason"}], "kind": "saved"}
     reasons: session_ended, already_delivered, prompt_busy, window_gone, ...
new: {"targets":   [{"name","pane","session_id","note_id","state","at"}],
      "delivered": [{"name","pane"}],               # state sent
      "waiting":   [{"name","pane"}],               # state waiting: can still arrive
      "skipped":   [{"name","pane","reason"}],      # session_ended, already_delivered, or a queue end state
      "kind": "saved"}
```

What changes for callers: a busy target, or one whose pane cannot be read, is no longer in `skipped` with `prompt_busy` or `window_gone`. It is in `waiting`. A caller that resent the note to skipped targets would now resend to fewer targets, which is right, because the waiting ones still get the note.

**Skill text that must change** (I did not edit it). In `~/dev/utils/skills/skills/foreman/SKILL.md:223`, replace "Read `delivered` and `skipped` (busy, ended or gone panes are skipped, never queued)." with:

> Read `targets`: each has `name` and `state` (`sent`, `waiting` or `ended`). A busy coordinator's note waits in the board's queue for up to 10 min and is typed when that coordinator is idle; `waiting` means it can still arrive, so do not send it again. `delivered`, `waiting` and `skipped` list the same targets by state.

## Acceptance evidence

| Acceptance line | Evidence |
| --- | --- |
| A busy coordinator gets the note when it becomes idle inside 10 min; after 10 min its row says "Not sent: still busy after 10 min" and nothing is typed later | Queue with a fake clock: `test/foreman/note_to_all_queue_test.exs:75` (typed one time at 599 s, then nothing at 700 s) and `:94` (expired at 600 s, nothing typed after it turns idle). Page: `test/foreman_web/live/note_to_all_live_test.exs:98` (waiting row turns "Sent"; the other row reads "Not sent: still busy after 10 min" with an amber dot; no key to that pane). Real scratch pane: `evidence/stub-logs.txt` and `evidence/final-states.txt` (coord-busy typed once by the preview's queue loop after it went idle; coord-late `expired`, its log empty). |
| An ended coordinator is listed "Not sent: ended" | `test/foreman/note_to_all_queue_test.exs:55` (ended at send, a `session_ended` row) and `:110` (ends while waiting). Page: `note_to_all_live_test.exs:67`, `test/foreman_web/live/sessions_live_test.exs:156`. |
| The CLI output lists every target with its state | Through HTTP: `test/foreman/note_to_all_cli_test.exs:24` (`targets` has each name with sent, waiting or ended; `delivered`, `waiting` and `skipped` are kept). Help: `:79`. Receipt replay makes no second message: `test/foreman/coordinator_note_test.exs:41`. Empty wire shape: `test/foreman/request_api_test.exs:63`. |
| `verify ui` of the result list at 1440 and 820, light and dark | `verify ui /sessions?note=13,14,15,16 --viewport <w>x<h> --local-storage phx:theme=<t>`. All 12 runs are clean (`evidence/final-verify.log`), and each result.json records the theme it rendered. Folders: `evidence/final-waiting-*` (Sent, Waiting ×2, Ended) and `evidence/final-done-*` (Sent ×2, Not sent: still busy after 10 min, Ended). 390x844 is included too. |
| Brief seams | The sender is not a target: `note_to_all_queue_test.exs:55`. The immediate check types only its own notes: `:156`. A monitor tick during Send's own check does not type the note again: `:124` (passed 5 runs in a row). The list stays after a reload, and bad ids show nothing: `note_to_all_live_test.exs:122`. A row per state, each with a dot: `:67`. |

Failing-first log: `evidence/red.log` (10 of 11 failed before any code change). The empty-note test passed at red because that behaviour already existed. I wrote three tests after the first green: the monitor-tick proof, reload by address, and no coordinators. They have no red log.

Updated old tests for the new behaviour: busy, missing and dialog panes now wait instead of being skipped (`coordinator_note_test.exs:121`, `:182`, `:315`; `guarded_delivery_test.exs:201`, where the broadcast case still asserts no key); the page tests (`sessions_live_test.exs:101`, `:148`, `:156`); and the empty wire (`request_api_test.exs:63`).

## Screenshots (all looked at)

- **Before (base `a72a5c3`, built from `git archive` in `/private/tmp/note-all/base`):**
  - `evidence/before-{1440x900,820x1180,390x844}-{light,dark}/`: `verify ui /sessions`, all clean (`evidence/before-verify.log`).
  - `evidence/before-send/*.png`: the base after Send, captured with Playwright because `verify ui` cannot click. It shows "Sent to 1 coordinator." and "Not sent to coord-busy, coord-late: the agent is busy."
  - Review sheets: `evidence/before-*-review.png`.
- **After (final code, preview PID 22280):**
  - `evidence/final-waiting-*` and `evidence/final-done-*` (verify ui).
  - Review sheets: `evidence/final-{waiting,done}-{1440x900,820x1180,390x844}-review.png`.
  - Playwright after Send: `evidence/after-send/final-send-1440x900-light.png`.
  - I looked at all six final sheets. Names line up in a column at 1440 and 820. At 390, the expired text wraps to two lines under its own column, and the note text truncates with the full text on hover. The dots read in both themes: green sent, blue waiting, amber expired, grey ended.
  - `evidence/after-waiting-*` and `evidence/after-final-*` are the same states from before a refactor that changed no output (`note_row` map). The final captures replace them.
- `verify css-tokens . --base a72a5c3 --tailwind _build/tailwind-macos-arm64-4.1.12`: clean, 34 tokens, 0 dynamic skipped (`evidence/css-tokens.log`). Without `--tailwind`, the tool looks for the binary under `~/dev/foreman/_build` and stops as incomplete.

## Try it

- **URL:** http://localhost:4828/sessions. Open "Note to all coordinators" and Send. An older note with every end state is at http://localhost:4828/sessions?note=9001,9002,9003,9004.
- **PIDs, left running:**
  - **22280**: the preview BEAM (`mix run --no-start /private/tmp/note-all/try-it-server.exs`, final code), started Fri Dec 4 14:34:34 2026. PID file: `/private/tmp/note-all/preview.pid`.
  - **2511**: the `tmux -L note-all-scratch` server, started Fri Dec 4 14:20:14 2026. Session `try-it` has stub agent panes `%0` (coord-idle), `%1` (coord-busy) and `%2` (coord-late). They run `evidence/stub_agent.py`, which draws an empty Claude-like box that the prompt reader reads, and appends each line it gets to `/private/tmp/note-all/{idle,busy,late}.log`.
  - Stopped by PID: the base preview 5668 (14:20:47) and the earlier after-previews 15716 (14:22:22) and 24476 (14:23:20).
- **Database:** `foreman_note_all_preview`. Config: `FOREMAN_CONFIG_DIR=/private/tmp/note-all/config`, `FOREMAN_ROLE=web`, `runtime_enabled: false`. Both tmux sockets are `note-all-scratch`. The `claude` and `pi` stubs are first on PATH. The script runs only the queue loop (`NOTE_QUEUE=1`, every 1 s) and refuses to start with any other database or socket. Env: `evidence/preview-env.sh`.
- **Seed:**
  - First seeding: `mix run --no-start /private/tmp/note-all/seed.exs` with the preview env.
  - To reset: `bash /private/tmp/note-all/reset-try-it.sh && bash /private/tmp/note-all/seed-old-note.sh`. I ran it after the last recording, so the state is fresh.
  - To see a busy coordinator become idle and another run past its hold without waiting 10 min: `bash /private/tmp/note-all/advance.sh` after a Send. It turns coord-busy idle and moves coord-late's `hold_until` into the past. The queue then types coord-busy's note and expires coord-late's.
  - Copies of all scripts are in `evidence/`.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-jsa.6/walkthrough.json`, 5 steps: open the form; Send (coord-idle Sent); the busy ones wait; the ended one is listed; the older note shows "Not sent: still busy after 10 min".
- **Record result:** exit 0, all 5 checks passed (`evidence/walkthrough-record.log`). The first try failed at step 1, because the panel covered the header button (`evidence/try-it/`). Step 1 now clicks `#side` first.
- **Video:** `evidence/try-it-final/page@478b61304570a288a7b535d7cea95019.webm` (11.7 s). I looked at the frames in `evidence/try-it-final/frames-review.png`.
- **The real queue into a real pane:** each Send from the page typed the note once into coord-idle's pane. After `advance.sh`, the queue loop typed it once into coord-busy's pane (`evidence/stub-logs.txt`, `evidence/busy-pane.txt`). This is a stub agent pane, not a real Claude.
- **How to stop:**
  ```sh
  kill 22280   # preview; check first: ps -p 22280 -o command=
  kill 2511    # note-all-scratch tmux server (its stub panes go with it)
  ```

## Review against a72a5c3 (Standards, then Spec, then Risk)

### Standards

- Fixed, Minor: the page had two switches on the same states (text and dot) and a narrating comment. They are now one `@note_rows` map.
- Not a finding (house state-machine rule): the row state is read from `Foreman.QueuedNote`'s stored state by `CoordinatorNote.result_state/1`. No code sets or decides a transition outside the machine. `note_results` is data refreshed from the database and changes no handled event.
- Open, Minor: the list of "sent" queue states (`entered`, `sent_started`, `sent_not_started`) is written in `result_state/1`, in `result_at/1` and in `QueuedNotes.run/1`. A shared group function on `QueuedNote` would remove the repeats. I left `queued_notes.ex` alone apart from `:ids`.
- Open, Minor: the not-entered and failed-while-typing words repeat the idea of `CardQuestionLine`'s lines, worded for a note. The spec names only four row states, so these two only show in rare cases.

### Spec (fm-jsa.6)

- Nothing is missing. There is one queue message per coordinator and registered session with a 600 s hold, the four row words come from the spec's table with a state dot, and the CLI lists every target with `name` and `state` (sent or waiting at return).
- Not asked for: the `?note=<ids>` address. I added it so the list survives a reload and `verify ui` (which cannot click) can capture it. It is small and read-only.
- Open for Ryan: "Waiting to send (working)" is the spec's one waiting text. It also shows when the target waits because of a draft in its box or a permission dialog, not only when it works.

### Risk (the board types into agent panes; a CLI output shape agents read changed)

- **Safety fact:** every key still goes through `QueuedNotes.run` → `type_source` → `PaneTyper`, and a note is typed only after it is claimed from `waiting` under its row lock and the pane's advisory lock. So Send's own check and the monitor cannot both type one note. Proof level 4: `note_to_all_queue_test.exs:124` holds Send's typing open, runs a monitor tick at the same time, and checks that nothing is typed twice; it passed 5 runs in a row. The existing `message_queue_test.exs:231` covers two runners on one pane. Replay of one CLI request makes no second message: `coordinator_note_test.exs:41` counts 1.
- **CLI shape:** the keys stay, and `targets` and `waiting` are added. The changed meaning of `skipped` and the skill text are above.
- **Open, not new:** the CLI path runs inside the receipt transaction in `AgentCommands` (35 s timeout), and the typing happens in it. The old broadcast typed inside the same transaction too.
  - If typing into many idle panes ever went past 35 s, the transaction would roll back, the notes typed in it would leave no rows, and the CLI would report "unavailable".
  - The check types at most one note per pane, which is the same amount of typing as before.
  - Moving the typing after the commit would need a change to the receipt code. I did not make it.
- **Open, Minor:** Send's check covers only its own notes. On a pane that already has an older waiting message (for example a card question), the note can be typed before it. Each pane still gets one text at a time.
- **Cleared:** `handle_params` is new on the Sessions page, and no other code patches `/sessions`. Without `note`, the list is nil. Bad or unknown ids show no list (`note_to_all_live_test.exs:122`).

## Other open items (new work for the coordinator; I created no tickets)

1. Skill text in `~/dev/utils/skills/skills/foreman/SKILL.md:223` (the proposed text is above).
2. The Sessions page note form keeps the typed text after Send, here and on the base, because the form assign does not change. A small fix would give the form a new id after each Send. I left it out to keep shared files small.

## Final gates

All runs used `MIX_TEST_PARTITION=note-all`, `TMPDIR=/private/tmp/note-all/`, PATH without Pi shims, and `--max-cases 4`. The checkout has no `.tool-versions`; OTP is 29.

| Gate | Result |
| --- | --- |
| Base full suite, before any change | 2413 tests, 28 failures (`evidence/base-tests.log`, `evidence/base-fail.txt`). That is main's 27 plus `CLIConfirmationTest "blocked HTTP and spool workers…"`, which passes on later runs. |
| Final full suite | 2427 tests, 5 properties, 27 failures (`evidence/full-final.log`) |
| Failure-name comparison | Against `/private/tmp/main-health/a.txt`: `comm -3` is empty (`evidence/full-final-main.comm`). Against the base: only the CLIConfirmationTest flake, which fails on the base and passes here (`evidence/full-final.comm`). |
| Touched suites (14 files: the three new ones, coordinator note, guarded delivery, sessions live, request API, CLI help, message queue, session message queue, queued notes, card question queue, CLI results, CLI confirmation) | 214 tests, 0 failures (`evidence/touched.log`) |
| `compile --warnings-as-errors --force`, `format --check-formatted`, `git diff --check`, Python `test/scripts` | All pass (`evidence/final-gates.log`) |
| `mix precommit --max-cases 4` | Stops at the existing hygiene finding `operator_path: 1` in `tickets/fm-4sj.md`, the same as the base (`evidence/precommit.log`, `evidence/base-hygiene.log`, `evidence/work-hygiene.log`; the three new test files have no findings). I ran the steps after it separately above. |
| `verify ui` (24 after runs, 6 before runs) and `verify css-tokens` | Clean |

This is not an all-green repository gate: the 27 failures and the hygiene finding were there before this work, and the failure set equals main's.

## Changed files (uncommitted)

- Modified: `lib/foreman/coordinator_note.ex`, `lib/foreman/queued_notes.ex` (the `:ids` option only), `lib/foreman_web/live/sessions_live.ex`, `lib/foreman/cli_help.ex`, `docs/sessions/bb-cli.md` (generated), `test/foreman/coordinator_note_test.exs`, `test/foreman/guarded_delivery_test.exs`, `test/foreman/request_api_test.exs`, `test/foreman_web/live/sessions_live_test.exs`
- New: `test/foreman/note_to_all_queue_test.exs`, `test/foreman/note_to_all_cli_test.exs`, `test/foreman_web/live/note_to_all_live_test.exs`
- No migration, no machine change, no change to the layout, the row actions or `app.css`.
