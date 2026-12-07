# fm-jsa.8 report: the half-sentence check on real sessions

Worktree: `foreman-worktrees/half-sentence`, branch `check/half-sentence`, base `2757b36`. Nothing is committed or pushed, and no ticket was changed. Evidence is in `builds/fm-jsa.8/evidence/`. Paths below are relative to that folder.

## Result

Both checks pass on real agents, on the scratch tmux server `half-sentence-scratch`.

**Half sentence.** I ran it 5 times on a real Claude Code 2.1.337 coordinator and 2 times on a real Pi 1.8 build (`anthropic/claude-opus-5-5`, pinned). In every run:
- the agent got the hand-typed sentence whole, as one prompt;
- while the half sentence was in the box, the card showed "Waiting to send: … is working." and nothing was typed;
- the card question was typed one time, after the agent had answered the sentence, never inside it.

**`foreman send`.** I ran it 2 times. The coordinator sent to the Pi build while the build was running `sleep 30`. Each time the text arrived one time, after the build had finished and replied "done". The CLI exited 0 with "sent, started: hs-build started to work on it." and "hs-build is idle.".

**One bug found and fixed.** A short Claude turn that only the hooks saw was recorded as "sent, not started", even though Claude had answered. The card then said "Sent. coordinator did not start to work on it." The fix is one call in `AgentSessions.saw_output/2`, with a test (finding 1). After the fix, 3 more Claude runs all ended "sent, started".

## Setup (as in fm-eww.5)

- **Scratch tmux server:** `tmux -L half-sentence-scratch` (socket `/private/tmp/tmux-504/half-sentence-scratch`, server PID 54641). Both board sockets point at it (`preview-env`). Every tmux command line in `commands.log` names this socket. I ran no command against the default server, `-L foreman` or `-L board`, not even `list-panes`.
- **Board:** this worktree, `mix phx.server`, `PORT=4844`, `FOREMAN_ROLE=all`.
  - Database: `foreman_half_sentence_preview`.
  - Config dir: `/private/tmp/half-sentence/config`, with `board.os_notifications = false` and one scratch repo `hs` (`/private/tmp/half-sentence/wt-build`, with ticket `hs-1`) that the cards are asked on (`scratch-files/foreman.toml`).
  - Scratch agent token: `/private/tmp/half-sentence/token`.
- **Real agents:**
  - **Coordinator:** Claude, started by the board's "Start main coordinator" button (headless click). Workdir `/private/tmp/half-sentence/coord`. I accepted the workspace trust prompt once (Down, Enter). As in fm-eww.5, the `bin/claude` wrapper swaps only the first prompt `/orient` for "Reply with the single word: ready" (`claude-wrapper.log`).
  - **Build:** Pi, started by the real `pi-window --pane hs-build … -- --model anthropic/claude-opus-5-5 --session-id <uuid>` from the coordinator's pane. It pinned Bifrost and sent the brief (`pi-window.log`).
- **Keeping agents off the live board:**
  - `ZDOTDIR=/private/tmp/half-sentence/zdot` sources `~/.zshrc`, then `agent-overrides`. That sets `FOREMAN_URL=:4844`, the scratch token and DB, and puts the stub `foreman` first on PATH.
  - The stub logs every call (`foreman-stub.log`). It passes on only `session-hook`, `session register` and `session report`, to this worktree's escript, with the URL and token forced to the scratch board. So the board gets Claude's hook status, as it would for real.
  - Every other call is logged only. Pi's two `foreman send coordinator "…"` replies to the tagged messages went nowhere.
- **Cards:** asked with this worktree's CLI from each agent's identity (`FOREMAN_SESSION=coordinator TMUX_PANE=%1` or `FOREMAN_SESSION=hs-build TMUX_PANE=%2`, `foreman ask decision hs-1 …`) against :4844 (`card-*.json`).
- **Hand typing:** `tmux -L half-sentence-scratch send-keys -t <pane> -l` one key at a time, 40 ms apart.
  - Half: `Repeat this sentence back to me word for word and add nothing else: the quick red fox`
  - Rest: ` jumps over seven lazy dogs.`, then `send-keys Enter`.
  - Question on the card: `What colour is a clear daytime sky? Reply with one word.`
- **Scripts:**
  - `run1.sh` drives one half-sentence run. It saves a pane capture each second (`<run>/caps/<HHMMSS.mmm>.txt`) and the queue row and session state each second (`<run>/db.log`). It also writes `timeline.log` and, headless, `ask-recorder.mjs` (`video/*.webm`, `recorder.log`, `held.png`, `done.png`).
  - `run2.sh` does the same for `foreman send`, with `session-recorder.mjs`.
  - `markers.sh` and `markers-send.sh` print the first capture that shows each step (`<run>/markers.txt`).
- **Pane size:** the coordinator window was 80x24, split, so the panes were 11–12 rows. After claude-4, I ran `resize-window -t coordinator: -x 200 -y 60`, and the captures now include 40 rows of scrollback. In claude-1 to claude-4 and pi-1, a long reply can scroll a row out of a 1 s capture. `pane-final.txt` (200 rows) has the whole turn for every run.

## Timeline: half sentence

Local times. Card events are from `recorder.log`, queue times from `db-final.txt`, and pane times from `markers.txt`.

| Run | Half typed (capture) | Ask pressed, line shown | Rest + Enter | Agent's answer (capture) | Question typed (queue claim → Enter) | Question in pane | Answer "Blue" | Result |
|---|---|---|---|---|---|---|---|---|
| claude-1 | 13:53:20.9 | 13:53:22.6, "Waiting to send: coordinator is working." | 13:53:39.97 | 13:53:42.7 | 13:53:47.94 → 48.41 | 13:53:49.1 | 13:53:50.2 | sent, started |
| claude-2 | 13:55:11.3 | 13:55:12.9, same | 13:55:38.30 | 13:55:39.6 | 13:55:45.60 → 46.09 | 13:55:46.1 | 13:55:47.2 | **sent, not started** (finding 1) |
| claude-3 (fix) | 14:05:55.4 | 14:05:57.3 | 14:06:14.30 | 14:06:17.1 | 14:06:21.83 → 22.30 | 14:06:22.5 | 14:06:24.7 | sent, started |
| claude-4 (fix) | 14:07:07.4 | 14:07:09.1 | 14:07:26.18 | 14:07:29.0 | 14:07:34.43 → 34.89 | in `pane-final.txt` (above the 11-row pane in the captures) | 14:07:37.6 | sent, started |
| claude-5 (fix) | 14:08:41.4 | 14:08:43.1 | 14:09:00.16 | 14:09:02.8 | 14:09:08.03 → 08.51 | 14:09:09.3 | 14:09:11.4 | sent, started |
| pi-1 | 13:59:25.6 | 14:01:30.8, "Waiting to send: hs-build is working." | 14:01:55.46 | 14:02:00.5 | 14:04:06.53 → 06.67 | 14:04:07.4 | 14:04:09.5 | sent, started |
| pi-2 | 14:09:56.1 | 14:11:58.6 | 14:12:15.72 | 14:12:18.1 | 14:14:20.79 → 20.92 | 14:14:21.8 | 14:14:21.8 | sent, started |

What the timeline shows:
- **Claude:** the board read the coordinator as `idle | screen` the whole time the half sentence sat in its box (`claude-*/db.log`). So the hold came from the prompt check (decision 2), not from a working state. The question waited 17–25 s with `claimed_at` empty, through 5 to 8 queue ticks.
- **Pi:** I waited until the board read the build as idle with the half sentence in its editor (`session state: idle` in `pi-*/timeline.log`), then pressed Ask. The row stayed `waiting`, with no claim, for 23 s (pi-1) and 17 s (pi-2) while the build was idle.
- **Pi delay:** the question reached Pi about 2 min after its answer. A Pi build sends the board no status reports (finding 3), so the board reads it as idle only after 120 s with no screen change.

## Timeline: `foreman send` to a working build

The command was the same each run (in `commands.log`):

```
FOREMAN_URL=http://127.0.0.1:4844 FOREMAN_TOKEN_FILE=/private/tmp/half-sentence/token FOREMAN_SESSION=coordinator TMUX_PANE=%1 /private/tmp/half-sentence/cli/foreman send hs-build 'Reply only: message send-N received.' --timeout 300 --wait
```

| Run | Task typed by hand ("Run … sleep 30 …") | Build starts `sleep 30` | `foreman send` started | Row 2 s later | `sleep 30` ends, build replies "done" | Tagged message typed (claim → Enter) | Build's reply | CLI exit |
|---|---|---|---|---|---|---|---|---|
| send-1 | 14:15:48.9 | 14:15:52.1 | 14:15:53.5 | `cli_send waiting` | 14:16:22.4 / 14:16:24.6 | 14:18:27.11 → 27.14 | 14:18:31.8 "message send-1 received" | 14:20:34, exit 0, "sent, started: hs-build started to work on it." / "hs-build is idle." |
| send-2 | 14:21:22.4 | 14:21:25.7 | 14:21:27.0 | `cli_send waiting` | 14:21:55.7 / 14:21:56.8 | 14:24:00.42 → 00.48 | 14:24:03.7 "message send-2 received" | 14:26:08, exit 0, same two lines |

- In both runs the text arrived after the build's turn had ended. Pi builds have no reports (finding 3), so that was 2 min later.
- The tag `[foreman from coordinator; reply with: foreman send coordinator "<text>"]` shows once in each final pane.
- With `--wait`, the CLI returned at the build's next idle, again 2 min after its reply.
- Video: the session page's output tab shows `sleep 30`, then "done", then the tagged message (`send-1/video-contact.png`).

## Evidence for each acceptance line

**1. "The two runs are recorded for Claude and for Pi, and each question arrived one time, after the hand-typed turn."**

- **Video:** `<run>/video/*.webm` for every run: the headless browser at 1440x900 on the card (claude-1…5, pi-1, pi-2) or on the build's session page (send-1, send-2). I checked the frames in `claude-5/video-contact.png` (card, then waiting line with Cancel, then question in the thread) and in `send-1/video-contact.png`.
- **Pane captures:** one each second, from before the half sentence to after the question's turn (`<run>/caps/`: 59–293 files per run).
- **Unbroken sentence:** each `pane-final.txt` shows the prompt as one turn. In `claude-5/pane-final.txt`:
  ```
  ❯ Repeat this sentence back to me word for word and add nothing else: the quick red fox jumps over seven lazy dogs.
  ⏺ the quick red fox jumps over seven lazy dogs.
  ✻ … done 2:09 PM
  ❯ [card question dcb83832-9d2e-4147-84f9-1a10c40c211c] What colour is a clear daytime sky? Reply with one word.
  ⏺ Blue
  ```
  `pi-2/caps/141421.828.txt` shows the same order for Pi: the sentence, then `the quick red fox jumps over seven lazy dogs.`, then `[card question bf0941d2-…] What colour…`, then `Blue`.
- **No question during the hold:** no capture between Ask and Enter has a `[card question` row. In every `db.log`, the row is `waiting` with an empty `claimed_at` until after the agent's answer.
- **Not inside the sentence:** `markers.txt` reports "captures where the question tag shares a line with the sentence: 0" for every run.
- **One time:**
  - Each card has exactly one queue row. Each row has one claim and one Enter (`db-final.txt`, rows 1–7).
  - Each final pane shows that card's tag once ("times this card's question tag shows in the final pane: 1" in each `markers.txt`).
  - The thread shows the question once (`recorder.log`).
- **`foreman send` one time:** rows 8 and 9 (`cli_send`) each have one claim. Each final pane has the tagged message once (`send-*/markers.txt`).
- **Held state at three widths:** `verify ui` of the held card, taken during the hold in claude-2 and pi-1, at 1440x900, 820x1180 and 390x844 (`claude-2/shots/held-*`, `pi-1/shots/held-*`, logs `*/verify-held-*.txt`).
  - All six are clean (exit 0), with no console, LiveView or layout errors.
  - The contrast warnings are on Ask, Wrong question and Withdraw. They are the same warnings fm-jsa.4 found on its base.
  - I looked at claude-2 1440x900, pi-1 820x1180 and pi-1 390x844: each shows the waiting line with Cancel under the card's box, and Ask disabled.
- **Repeats:** every run was done at least two times with the same result: half sentence on Claude 5 times, on Pi 2 times, and `foreman send` 2 times. The one difference is claude-2's delivery result, which is the bug.

**2. "fm-zgd.17.6 is closed with a reason that names this evidence."** The coordinator closes it. Proposed close reason:

> Replaced by fm-jsa.4 (Ask waits in the safe-send queue). Proved on real sessions by fm-jsa.8 (builds/fm-jsa.8/report.md): Ask while a half-typed sentence sat in a real Claude's and a real Pi build's prompt showed "Waiting to send", typed nothing, and the question arrived one time after the hand-typed turn (runs claude-1…5, pi-1, pi-2, with video and pane captures).

## Findings

1. **Fixed: a short turn that only the hooks saw ended "sent, not started".**
   - **What happened (claude-2):** the question was typed and entered at 13:55:46.09. Claude's UserPromptSubmit hook moved the coordinator to working at 46.57, and its Stop hook moved it to idle at 47.87. Claude answered "Blue". The queue ticks every 3 s and missed the 1.3 s working window. At 10 s the row ended `sent_not_started`, and the card said "Sent. coordinator did not start to work on it." with Focus terminal.
   - **Cause:** the hook path (`Sessions.signal` → `AgentSessions.saw_output` → lifecycle step to working) never told the queue. The screen path (`observe_status`) already does, on `:output_changed`.
   - **Fix:** in `saw_output/2`, call `QueuedNotes.observe_target(id, now: now)` after the step. This is the same call `observe_status` makes. Diff: `fix.diff`, `lib/foreman/agent_sessions.ex` +9 −4.
   - **Test:** `test/foreman/message_queue_test.exs`, "a short working turn seen only by the hooks between queue ticks records started". It failed before the fix (`red-hook-start.log`: `left: "sent_not_started"`) and passes after it (`green-hook-start.log`, 36 tests, 0 failures).
   - **In the running app:** rows 4–6 (claude-3, 4 and 5) were marked `sent_started` 0.4 s after the UserPromptSubmit hook call, before the next queue tick (`foreman-stub.log` vs `db-final.txt`).
   - Claude answers short questions in about 1 s, so before the fix many card questions would have shown this false line.
2. **Left open (spec copy): the waiting line says "is working" when the session is idle with a draft.** In every run the session was idle (`idle | screen` for Claude, `idle | activity` for Pi), and the hold came from the text in its box. The card still read "Waiting to send: coordinator is working." That is the spec's copy (UI states table), so I did not change it. Ryan may want a line for the draft case, for example "Waiting to send: coordinator has text in its prompt."
3. **Left open: Pi builds send no status reports, so every queued message waits about 2 min after a Pi turn ends.**
   - `pi-window` does not load the `foreman-wait` extension or anything that runs `foreman session report`. The stub log has only `session register` from Pi.
   - So the board reads a Pi build as idle only after 120 s with no screen change (`SessionStatus.activity/1`).
   - Safe-send works, just slowly: Ask, `foreman send` and `--wait` each took about 2 min after the build stopped.
   - Session-status decision 5 says the launcher passes the extension. Worth a check on the skills side.
4. **Minor, left open: the session page's "Live · updated 30 min ago" for a build whose screen changes all the time.** The line uses `last_seen_at`, and a Pi build updates that only on `session register` (`session_live.ex`, `#session-live-line`). Seen in `send-*/recorder.log`.
5. **Note (finding 2 of fm-eww.5 again):** the board-launched coordinator's row has no `pane_id` (`db-final.txt`). Asks, card questions and `foreman send` from it still worked here.

## Cost of the real agents

- **Pi:** the footer reads `$0.174 (sub)` at the end. That covers the pin, the brief, 2 sentences, 2 card questions, 2 sleep tasks and 2 tagged messages.
- **Claude:** on the Claude Ultra plan, no cost is shown. It had 11 turns: ready, 5 sentences and 5 card questions (`foreman-stub.log`: 11 UserPromptSubmit).

## Processes

All were started by me and stopped by PID or by `kill-server` on the scratch socket only (`commands.log`, `pids.log`).

| What | PID | Started | Stopped |
|---|---|---|---|
| Base test run (`mix test`) | 5260 | 13:39 | exited by itself |
| Scratch tmux server `half-sentence-scratch` | 54641 | 13:48:28 | `tmux -L half-sentence-scratch kill-server` at the end. That also ended claude 59991 (13:49:17), pi 70420 (13:50:15), their shells 59647 and 70004, and `sleep` 54642. |
| Board 1 (beam) | 54649 | 13:48:28 | `kill 54649`, to load the scratch repo; its esbuild 54954 and tailwind 55147 exited with it |
| Board 2 (beam) | 79487 | 13:51:17 | `kill 79487`, to run the fixed code; esbuild 79889 exited; tailwind 79888 exited by itself before I checked it |
| Board 3 (beam) | 38050 | 13:58:38 | `kill 38050` at the end; tailwind 38171 and esbuild 38172 exited with it |
| Headless recorders and capture loops | per run, in `commands.log` | | exited at the end of each run |

At the end, nothing listens on 4844, the scratch socket has no server, and the base test run is gone. I also ran one short `mix run --no-start -e 'Application.ensure_all_started(:foreman)'` against the scratch DB by mistake. It started and stopped the app at once, with no web server, and touched only the scratch DB. The scratch DB `foreman_half_sentence_preview` and `/private/tmp/half-sentence` are left in place.

## Review and gates (code changed)

- **Review** against `2757b36`, axes run one after another (`review.md`). Standards: 0 findings. Spec: 0. Risk: 0. The lock order is the same as `observe_status`'s, and the running app proves the fix.
- **Touched suites:** 22 files (agent_sessions*, card_question_queue, guarded_*, message_queue*, queued_note*, session_hooks, session_message_queue, session_report*, session_send, session_status*, session_waiting) plus sessions_test. Result: 359 tests, 10 failures, all in SessionsTest and all on the base list (`focused.log`).
- **Base full suite**, before any change: 2652 tests, 6 properties, 29 failures (`base-test.log`, `base-failures.txt`). That is main's 27 plus 2 escript flakes, CLITransportTest and DocCheckEscriptTest. They ran while I was building the escript.
- **Final full suite:** 2653 tests, 6 properties, 27 failures (`final-full.log`, `final-failures.txt`).
  - `comm -13 base-failures.txt final-failures.txt`: empty.
  - `comm -3` against `/private/tmp/main-health/a.txt`: empty (`final.comm`).
- **Other checks** (`final-gates.log`): `mix format --check-formatted` exit 0, `git diff --check` clean, `compile --warnings-as-errors` clean, Python `test/scripts` OK.
- **`mix foreman.hygiene`:** stops at the base's `operator_path: 1` finding (`hygiene.log`). That is the same finding in `tickets/fm-4sj.md` that fm-jsa.7 reported. Neither changed file has a home path.
- **OTP:** 29; the repo has no `.tool-versions`.

Changed files (uncommitted): `lib/foreman/agent_sessions.ex`, `test/foreman/message_queue_test.exs`.

## New work for the coordinator (no tickets created)

- Finding 2: copy for a message held by a draft (spec question for Ryan).
- Finding 3: Pi builds send no status reports, so queued messages wait about 2 min. Check session-status decision 5 in `pi-window`.
- Finding 4: "Live · updated" uses `last_seen_at` (minor).
- Close fm-zgd.17.6 with the reason above.
