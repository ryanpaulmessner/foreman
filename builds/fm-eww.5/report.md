# fm-eww.5: a real restart on a test socket

Worktree `foreman-worktrees/real-restart`, branch `check/real-restart`, base `775d035`. **No code was changed**, and nothing was committed or pushed. No ticket was changed. Evidence is in `builds/fm-eww.5/evidence/`.

**Result:** I ran it three times, and all three gave the same result. After `tmux -L real-restart-scratch kill-server`:
- the banner showed both sessions within 4 s;
- nothing started before the press;
- one press brought back the real Claude coordinator and the real Pi build;
- each agent answered with the code word it had been given before the first restart: TANGERINE-42 and MARBLE-17.

Each ended page showed a saved screen 21–27 s old in runs 1 and 3. In run 2 it was 58–61 s old. You answered the question about the 60 s bound (card 844ba480): "Pass as is".

I found two things that are left open (findings 2 and 3). Finding 2 is a real gap in where a resumed Pi build opens.

## Setup

- **Scratch tmux server:** `tmux -L real-restart-scratch` (socket `/private/tmp/tmux-504/real-restart-scratch`). Both board sockets point at it.
- **Board:** this worktree, `mix phx.server` on port 4838 with `FOREMAN_ROLE=all`.
  - Database: `foreman_real_restart_preview`.
  - Config dir: `/private/tmp/real-restart/config`, with `board.os_notifications = false`. A `mix run` check printed `OsNotifications.enabled?` = false.
  - Environment: `evidence/preview-env`.
- **Real agents:**
  - **Coordinator:** Claude Code 2.1.337, started by the board's own "Start main coordinator" button (headless click). Workdir `/private/tmp/real-restart/coord`. I accepted the workspace trust prompt once.
  - **Build:** Pi 1.8.0 on `anthropic/claude-opus-5-5`, started by the real `pi-window --pane rr-build … -- --model anthropic/claude-opus-5-5 --session-id <uuid>` from the coordinator's pane. `pi-window` pinned Bifrost and sent the brief (`evidence/pi-window.log`).
  - Pi sessions are stored in `/private/tmp/real-restart/pi-sessions`, not `~/.pi/agent`.
- **Conversations:**
  - Coordinator: "ready", then "Remember this code word for later: TANGERINE-42. Reply only: noted.", then "Reply only: ok" before each kill.
  - Build: a brief with "Remember this code word for later: MARBLE-17 … Reply only: noted.", then "Reply only: ok" before each kill.
  - After each resume, both were asked: "What code word did I ask you to remember before? Reply with the code word only."
- **Keeping the agents off the live board:**
  - **The problem:** the board starts agents with `$SHELL -ilc`, and Ryan's `~/.zshrc.local` sets `FOREMAN_URL=…4747` and the live token. It also puts `~/.local/bin` (the real CLI) first on PATH. Agents started that way would have reached the live board.
  - **What I did:** I set `ZDOTDIR=/private/tmp/real-restart/zdot` in the tmux server's environment. Its `.zshrc` sources `~/.zshrc`, then `evidence/agent-overrides`:
    - `FOREMAN_URL=:4838`;
    - no token file;
    - `PGDATABASE` and `DATABASE_URL` set to the scratch database;
    - the stub `foreman` first on PATH.
  - **Result:** all 27 `foreman` calls from the agents went to the stub (`evidence/foreman-stub.log`): Claude's session hooks, and Pi's relay `session register`. The board log has no `/api/commands` request.
- **Build registration:** the stub logged Pi's `session register`. `evidence/register-build.exs` ran the board's own two functions against the scratch database: `SessionRegistry.register/1` (what `foreman session register` runs) and `AgentSessions.record_dispatch/2` (what the dispatch in `pi-window --bead` runs). It used the pane, the Pi session id, the model and the parent "coordinator" (`evidence/register-build.log`; `resumable?` was true).
- **Two scratch-only workarounds.** Both are written in `evidence/commands.log`:
  1. `bin/claude` passes every argument through unchanged, except the one first prompt `/orient`, which it swaps for "Reply with the single word: ready" (`evidence/claude-wrapper.log` shows the real argv).
     - Why: the board sends `/orient` when it starts or resumes the main coordinator. The real orient skill reads `tmux -L foreman`, Ryan's live panes and `~/dev`, which this check must not touch.
     - The command line is otherwise the real one: `--resume <id> --settings <hooks>`.
  2. A symlink makes the Pi session file visible where the board looks for it (finding 3).

## What I ran

- `evidence/run.sh <n>` does one round. Its command lines with the socket are in `evidence/commands.log`, 23 lines on `real-restart-scratch`. Each round:
  1. Sends "Reply only: ok" to both agents and waits 20 s.
  2. Captures the panes and the database rows.
  3. Starts the headless recorder (`evidence/recorder.mjs`, Playwright chromium, headless, video 1440x900) with /sessions open.
  4. Runs `kill-server`, then starts the scratch server again with only a `hold` pane.
  5. Waits for the offered banner, and opens each ended page.
  6. Takes `verify ui` shots.
  7. Checks rr-build in the banner and presses Resume.
  8. Asks both agents for the code word.
- `pi-window` used plain `tmux` with `TMUX=/private/tmp/tmux-504/real-restart-scratch,…` (line 6 of `commands.log`).
- No command touched the default server, `-L foreman` or `-L board`. Not even `list-panes` was run there.

## Timeline

The full table is in `evidence/timeline.md`. Times are UTC.

| | Run 1 | Run 2 | Run 3 |
|---|---|---|---|
| Last snapshot (coordinator / build) | 15:58:53.0 / 15:58:56.1 | 16:00:45.6 / 16:00:48.6 | 16:04:51.8 / 16:04:54.9 |
| Kill | 15:59:17 | 16:01:45 | 16:05:16 |
| Restart detected (batch) | 15:59:17.3 | 16:01:46.6 | 16:05:19.2 |
| Banner shown (browser) | 15:59:17.8 | not measured (old done banner was open; fixed in the recorder for run 3) | 16:05:19.7 |
| Resume pressed | 15:59:43.6 | 16:02:12.0 | 16:05:44.9 |
| Both rows Resumed | 15:59:48.1 | 16:02:17.1 | 16:05:50.0 |
| Code word answers | TANGERINE-42, MARBLE-17 | same | same |

## Evidence for each acceptance line

**1. Separate tmux socket with a scratch board; Ryan's live tmux servers not touched.**
- `evidence/commands.log` has every tmux command line, each with `-L real-restart-scratch` or the scratch `TMUX` socket path.
- `evidence/preview-env` sets `FOREMAN_PLANNING_TMUX_SOCKET=real-restart-scratch` and `FOREMAN_EXTERNAL_TMUX_SOCKET=real-restart-scratch`.
- The board's database is `foreman_real_restart_preview`.

**2. After `kill-server`: the banner lists the sessions within two ticks; Resume brings back a Claude coordinator and a Pi build; each continues its conversation.**
- **Banner within two ticks:** the tick is 3 s. The banner showed in under 1 s (run 1) and under 4 s (run 3). Run 2 was detected 1.5 s after the kill second.
  - The banner reads "2 sessions ended when tmux restarted, just now.": coordinator (main, checked, Idle) and rr-build (build, pi · anthropic/claude-opus-5-5, Working, "not checked: paid model").
  - Evidence: `run-<n>/recorder.log`, `run-<n>/banner-offered.png`, `run-<n>/db-after-kill.txt`.
- **Nothing before the press:** the pane list just before each press is `%0:sleep` only (`run-<n>/timeline.log`).
- **Resume:** the recorder checked rr-build ("Resume 2 sessions") and pressed it. The rows went Starting… → Resumed, coordinator first, then the build. The done line read "2 resumed, 0 not resumed." (`recorder.log`, `banner-done.png`, `db-after-resume.txt`: both rows `resumed`, batch `done`).
- **Claude command line after the resume:** `claude --resume 9dedda2d-… --settings {hooks…}` (`run-1/agent-processes-after-resume.txt`).
- **Pi command line after the resume:** `pi --model anthropic/claude-opus-5-5 --session-id 020eb36c-…`. The pane shows "Bifrost pinned", then `continue`, and the footer `● Bifrost · pinned … claude-opus-5-5` (`run-1/after-resume-2.txt`).
- **Continues its conversation:**
  - **Coordinator** (`run-1/after-resume-1.txt`; also run-2 and run-3): the resumed pane shows the earlier turns. After "What code word did I ask you to remember before?…" it answers `⏺ TANGERINE-42`.
  - **Build** (`run-1/after-resume-2.txt`):
    - After `continue`, Pi wrote "…the brief only asked me to remember the code word MARBLE-17…".
    - To the question, it answered `MARBLE-17`.
    - Runs 2 and 3 give the same answers (`run-2/after-resume-2.txt`, `run-3/after-resume-2.txt`; `timeline.log`: "answers: %1=TANGERINE-42 %2=MARBLE-17").
  - The code words were given once, before run 1. Runs 2 and 3 resumed the same conversations again.
- **Each session has one pane:** `run-<n>/panes-after.txt` shows hold, coordinator and rr-build, one pane each.

**3. Each ended page showed a screen at most 60 s older than the restart.**
- Before Resume, the recorder opened each ended page (`?tab=output`). `verify ui` took the same pages at 1440x900, 820x1180 and 390x844. All 18 runs exit 0 and are clean. I looked at the contact sheets `run-<n>/contact-ended.png` and `contact-banner.png`, and at full size for run 2's coordinator and runs 1 and 3 at 1440.
- Every page shows the saved screen and the line "Screen from …, saved N s before the session ended."
- Ages:
  - **Run 1:** 24 s (coordinator) and 21 s (build).
  - **Run 2:** 60.9 s and 57.9 s, before the detected restart. The coordinator's saved screen is 59.4–60.4 s older than the kill command. The page said "saved 60 s before the session ended".
  - **Run 3:** 27 s and 24 s.
- Run 2 is finding 1. You answered "Pass as is": the bound is 60 s plus one 3 s tick.

**4. Evidence (a short video or screenshots and the commands) in the ticket's evidence folder.**
- **Videos:** `run-1/video/*.webm` (36 s), `run-2/video/*.webm` and `run-3/video/*.webm` (41 s). I looked at the frames of runs 1 and 3 in `run-<n>/video-contact.png`: old banner → kill → offered banner → ended page → check rr-build → "Resuming 2 of 2…" → "2 resumed, 0 not resumed."
- **Screenshots:** `run-<n>/shots/verify-{banner,ended}-<size>/` (copies of `~/.cache/verify/runs/20261207-1059*`, `-1101*` and `-1105*`), plus the recorder's own PNGs.
- **Commands:** `evidence/commands.log`, `run.sh`, `recorder.mjs` and `register-build.exs`.
- **Pane captures:** `run-<n>/before-<pane>.txt` (before the kill) and `after-resume-<pane>.txt`.
- **Times:** `timeline.md`.

## Findings

1. **The saved screen can be up to about 63 s old (answered: pass as is).**
   - Why: a changed screen is saved at most once per 60 s, and the check runs on the 3 s monitor tick. A kill in the 3 s after the 60 s mark, before the next tick, gives 60–63 s.
   - Run 2 hit this: "Reply only: ok" was sent 36 s after the last save, and the kill came just as the 60 s passed. The saved screen does not have that last turn.
   - Card 844ba480, answered "Pass as is". No code change.
   - The spec line "at most 60 s older than the restart" could say "60 s plus one tick".
2. **A resumed Pi build opens in its own window, not in its board-launched coordinator's window (left open).**
   - **What happened:** in all three runs rr-build came back as `scratch:rr-build`, a new window in tmux session "scratch". Before the first kill it was in the coordinator's window (`run-1/panes-before.txt` and `panes-after.txt`).
   - **Cause:** `SessionLaunch.parent_pane/2` needs the parent row's `pane_id`. A coordinator started by the board (`Sessions.launch_coordinator`, the "Start main coordinator" button and the batch resume) gets a row with `pane_id` NULL (`AgentSessions.sync_planning/2` is called with no `:pane`; `db-before-kill.txt` shows the empty pane). So Decision 20, "a Pi build in its live coordinator's window", never holds for such a coordinator. The epic's line "then the checked Pi build in the coordinator's window" also fails in a real run.
   - **Why fm-eww.4 missed it:** its demo rows were written with pane ids.
   - **Why I did not fix it:** it is not a recovery bug, and changing where a single Resume opens a pane is an ask-first boundary.
   - **Suggested ticket:** record the pane (or the window) of a board-launched coordinator on its row, or let `parent_pane` find the coordinator's window by `@foreman-session`. Also check the case where the board socket and the default socket are different servers: then a build and its board coordinator can never share a window.
3. **The board looks for Pi session files in a folder Pi does not use when `PI_CODING_AGENT_SESSION_DIR` is set (left open; previews only).**
   - With that variable set, Pi stores sessions flat: `<dir>/<time>_<id>.jsonl`. `AgentSessions.resumable?/1` looks in `<dir>/--<cwd>--/`. The board's `runtime.exs` maps the same variable to `pi_sessions_dir`, so a preview with real Pi says "The Pi session file is not available."
   - Ryan's real setup uses the default folder, where Pi does group by cwd, so the live board is not affected.
   - In this check, I added a symlink from the expected path to the real file (`commands.log`, 10:56).
   - Suggested small fix: when the folder comes from `PI_CODING_AGENT_SESSION_DIR`, also look in `<dir>/*_<id>.jsonl`.
4. **Minor: a board-launched main coordinator shows "claude · model unknown" in the banner.** Its row has no model (`planning_fields/2` takes the model from the parent, and the main coordinator has none). This is not a paid-model risk, but Ryan does not see the model before he presses.
5. **Note for the next real check: the `/orient` first prompt cannot run in a scratch test.** The orient skill reads Ryan's live tmux servers, so a real main-coordinator start or resume in isolation needs the swap described in Setup.

The fm-eww.4 open item ("Its old pane is still open" on a single Resume) did not show here. The new server reused `%1` and `%2` each time, and the banner cleared the old pane ids before it started each session. I did not try a single Resume.

## Cost of the real agents

- **Pi:** the footer read `$0.090 (sub)` at the end of run 3, for the whole conversation (pin, brief, 3 "ok"s, 3 `continue` turns, 3 questions).
- **Claude:** on the "Claude Ultra" plan, no cost shown; 11 turns in all (`foreman-stub.log`: 11 UserPromptSubmit).

## Processes

See `evidence/pids.md`.
- **Board:** PID 2140 (started 10:54:21), stopped by `kill 2140`. Its tailwind watcher, PID 2460 (10:54:24), was left with parent 1, and I stopped it by PID.
- **Scratch tmux servers:** 2137, 33419, 42416 and 52907. Each was ended with `kill-server` on `real-restart-scratch` only. That also ended the real claude and pi processes in it.
- **At the end:** port 4838 does not answer, the scratch socket has no server, and no process runs under /private/tmp/real-restart.
- The scratch database `foreman_real_restart_preview` and `/private/tmp/real-restart` are still there.

## Gate

- **Code:** no code changed, so there is no diff to review, and `mix precommit` and the touched suites do not apply. `git status` is clean.
- **Base suite:** run once before anything else, as the brief asks: `6 properties, 2561 tests, 27 failures` (`evidence/base-test.log`, `base-failures.txt`). `comm -3` against `/private/tmp/main-health/a.txt` prints nothing.
- **OTP:** 29; the repo has no `.tool-versions`.

## New work to file (coordinator)

- Finding 2: Pi build placement for board-launched coordinators (Decision 20). Important for the epic's acceptance line on placement.
- Finding 3: Pi session lookup with `PI_CODING_AGENT_SESSION_DIR` (small).
- Finding 4: model of a board-launched main coordinator (minor).
- Optionally, the spec wording from finding 1.
