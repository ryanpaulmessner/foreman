You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/last-screen, branch feat/last-screen). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-eww.2: the board keeps each session's last screen. Today an ended session's page is often empty ("No output was saved for this session."), because a screen is saved only when Ryan stops or parks a session or had its page open. After this ticket the monitor saves the last 200 lines of each live session at most one time per 60 s and only when its output changed, the board's launch lines save the screen when the agent exits, and the ended page says how old the screen is and where it came from.

## Read first
- `AGENTS.md`; `tickets/fm-eww.2.md` (the full ticket) and its epic `tickets/fm-eww.md` (non-goals and ask-first boundaries).
- `docs/specs/session-recovery.md` and `docs/specs/session-recovery.design.md`.
- `lib/foreman/session_monitor.ex`, `lib/foreman/session_status_observer.ex` and `lib/foreman/agent_sessions.ex` (main now reads the screen of Claude panes for the status: reuse a capture the monitor already made on that tick when there is one; do not add a second capture of the same pane on the same tick), `lib/foreman/session_capture.ex`, `session_captures.ex`, `pane_capture.ex`, `lib/foreman_web/pane_reader.ex` if it is on this base (the output tab's save step), `lib/foreman/session_launch.ex` and the coordinator launch (the two launch lines), the `session capture` command in `lib/foreman/cli.ex`, `lib/foreman/session_lifecycle.ex` (the `exited` end and the end reason from the ticket before this one), `lib/foreman_web/live/session_live.ex` (the ended page), and their tests.

## Tickets
fm-eww.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the monitor with a fake tmux runner and a fake clock (at most one save per 60 s per session; no save when the output did not change: 10 idle sessions for 10 minutes cause none; a monitor save never replaces a save from exit, stop or park), the launch lines (the agent's exit calls `foreman session capture`; for a session on the default tmux server that call ends the row with the reason exited while the pane's press-enter line still shows), and LiveView tests for the ended page ("Screen from <time> ago" and its source, for each source).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 038d2330b71ea9f48a497ea709fa391c7748af26 before printing the marker: Standards, Spec (fm-eww.2) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Limits are ask-first boundaries: never more than one save per 60 s per session, never more than 200 lines.
- Count tmux commands per tick in a test and state the numbers: the save reuses the status capture where one exists.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. A screen save writes `session_captures`, not the session row; keep it out of the session row's transaction.
- Do not change what a single Resume does, and do not change Ryan's Pi or Claude settings. The build launcher in the skills repo (`pi-window`) is another ticket: do not touch ~/dev/utils/skills.
- Copy for the ended page is in the spec's UI states; use it exactly.
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server today, if you need a real Claude there.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L last-screen-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=last-screen`, `TMPDIR=/private/tmp/last-screen/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4819` against a scratch dev database (`foreman_last_screen_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L last-screen-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed ended sessions whose screen came from each source (the monitor, the agent's exit, Stop, Park, the open page) and one with none. States: the ended page for each, with "Screen from <time> ago" and its source. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.2 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.2.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 038d2330b71ea9f48a497ea709fa391c7748af26 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.2/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.2 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.2/report.md`. Then print LAST-SCREEN DONE alone on the last line.
