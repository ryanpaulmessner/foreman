You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/board-stops, branch fix/board-sigterm). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Diagnose and fix fm-dwo. Since the live board was updated to the new code on 2026-12-07 at 17:19, its server gets a SIGTERM every 30 to 40 minutes: `~/Library/Logs/foreman/board-wrapper.log` has "mix phx.server exited (0)" at 17:59:13, 18:30:52, 19:11:29, 19:48:32 and 20:23:56, and `board.log` has "[notice] SIGTERM received - shutting down" each time. `board.sh` starts it again after 5 s, so the board is down for seconds, and calls in that time are lost. At 17:58 two scratch boards in foreman worktrees (ports 4848 and 4852, `FOREMAN_ROLE=all`, started by hand as `mix phx.server`) got a SIGTERM too. Name the sender with evidence, fix it, and prove a board runs past the interval with no stop.

## Read first
- `AGENTS.md`; `tickets/fm-dwo.md`.
- Read only: `~/.config/foreman/board.sh` and `~/.config/foreman/board-log.py` (how launchd runs the board: board.sh, then board-log.py, which starts `mix phx.server` in a new session and forwards TERM, INT and HUP to its process group), `~/Library/Logs/foreman/board-wrapper.log`, `~/Library/Logs/foreman/board.log` (no timestamps on most lines).
- The places where the board starts outside programs: `lib/foreman/previews/devserve.ex` (`Port.open` of `timeout --signal=TERM --kill-after=5 180 devserve …`), `lib/foreman/requests/try_it_gate.ex` (a `timeout … git fetch`), `lib/foreman/session_process.ex` (kill by PID with an identity check), and every `System.cmd` / `Port.open` in `lib/`. Also `~/dev/utils/skills/skills/devserve/scripts/devserve` (read only): its `stop`, its launcher and its signal handlers.
- What the coordinator saw at the 20:23:56 stop (a ring of process snapshots, one each second): no `kill`, `pkill` or `launchctl` process in the last 40 s; one board child `timeout --signal=TERM --kill-after=5 180 devserve logs devserve-report_system-feat_chat_composer_f-….service` that started at 20:23:15, 41 s before the stop. A new ring with all young processes (pid, ppid, pgid, age, args) is being saved for the next stop under the coordinator's scratchpad, folder `sigwatch2-*` in `/private/tmp/claude-504/-Users-ryanmessner-dev-work/72a81205-64f8-4cd8-a953-b9839739530a/scratchpad/`; read it if it has ended (its last file is the second of the stop).

## Tickets
fm-dwo (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `diagnosing-bugs`: reproduce first on a scratch board, then name the cause with evidence. Ideas, cheapest first:
  1. GNU `timeout` (coreutils 9.11 at /opt/homebrew/bin/timeout) signals its whole process group when the limit ends, after it tried to make its own group. Check what process group a `Port.open` child gets on macOS under `mix phx.server`, and whether a `timeout … devserve …` that runs past its limit (hold devserve's registry lock, or use a stub `devserve` that sleeps) sends TERM to the BEAM. Use a short limit through a test seam, not 180 s.
  2. What runs every 30 to 40 minutes or on a shared trigger in the new code (preview reconcile, forge sync, finish notifications, restart recovery, session fallback) and starts an outside program.
  3. Whether the signal reaches the BEAM directly or through `board-log.py` (it forwards TERM, INT and HUP).
  A scratch board that runs the worker (`FOREMAN_ROLE=all`) with stub `devserve`, `gh` and `tmux` targets is the place to try each idea.
- `tdd`: a failing test first for the fix.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 3deef75adf2c1ebd2e5cd3f33007a290d4c56614 before printing the marker: Standards, Spec (fm-dwo) and Risk (outside programs the board starts must still be stopped when they hang). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Never signal, restart or attach to the live board, its launchd service or its processes (PIDs under `board.sh`). Read-only looks only: `ps -p <pid> -o pid=,ppid=,pgid=,lstart=,comm=`, the two log files, SELECTs on `foreman_dev`.
- Do not run `pgrep -fl` or `ps -E`. Do not print process environments.
- The test suite cannot reach the live board any more (fm-txy is in your base); keep it so.
- If the cause is in `devserve` (the skills repo) or in `board.sh` / `board-log.py` (Ryan's config), do not edit those: write the exact change in the report, and make the board side safe where it can be (for example start outside programs in their own process group and stop them by PID).
- If you cannot reproduce it in 90 minutes, stop and report what you ruled out, with evidence, and the next instrument you propose.
- No visible browser window, for any check: headless only. This work needs no browser.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L board-stops-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=board-stops`, `TMPDIR=/private/tmp/board-stops/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None. Scratch boards: `PORT=4854` (and 4856 if you need a second), `FOREMAN_ROLE=all`, scratch dev databases (`foreman_board_stops_preview*`), their own `FOREMAN_CONFIG_DIR` and token file in /private/tmp, and a scratch tmux server (`tmux -L board-stops-scratch`) as both sockets. Stop your processes by PID and say so in the report.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-dwo "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-dwo --question "<question>" --text $'What: …\nPart of: one-off bug fix\nFrom: found while building fm-dwo\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- The sender is named with evidence that can be repeated (a scratch board that gets the SIGTERM on demand before the fix).
- After the fix the same steps leave the scratch board running, and a test covers it.
- Every other place where the board starts an outside program is checked for the same fault and listed in the report.
- Touched suites green; full-suite failures equal the base's (compare against 3deef75adf2c1ebd2e5cd3f33007a290d4c56614 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds, or the 90 minute limit in Decisions applies.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-dwo/report.md: the cause with evidence, the steps to reproduce, what changed, tests, changes you propose outside this repo, review findings per axis, anything open, final gate output, every PID you started and stopped. Use the `foreman` skill's best-effort sender for `foreman report fm-dwo --path /Users/ryanmessner/dev/foreman/builds/fm-dwo/report.md`. Then print BOARD-STOPS DONE alone on the last line.
