You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/seen, branch feat/seen). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-2a4.3: the board knows which sessions Ryan has seen. A later ticket shows "Done" for a session that finished and that he has not looked at yet; for that the board must know when he looked. A session is seen when its pane is in front in a focused terminal (tmux tells the board which pane each client shows), when its page shows the Recent output tab in a focused, visible browser tab for 2 s, or when he says so. This ticket stores the seen time; nothing new shows on a page.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.3.md` (the full ticket) and its epic `tickets/fm-2a4.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-polish.md` and `docs/specs/sessions-polish.design.md`.
- `lib/foreman/session_monitor.ex`, `lib/foreman/session_status_observer.ex`, `lib/foreman/session_tmux.ex`, `lib/foreman/session_targets.ex` (the two listings the monitor makes each tick, one per tmux server), `lib/foreman/agent_session.ex`, `lib/foreman/agent_sessions.ex`, `lib/foreman_web/live/session_live.ex` and the page script that reports visibility for the output reader (`assets/js`), `lib/foreman_web/pane_reader.ex` if it is on this base, and their tests. `man tmux` for `list-clients` formats (`client_flags` with focused, `client_activity`, `client_session`, the active window and pane of a client's session).

## Tickets
fm-2a4.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: one pure function that decides seen (input: the session's pane, the tmux clients with active pane, focus and last activity, the board page signal; one test per rule: active pane in a focused client on two ticks in a row; one tick only is not seen; a client with no focus fact and activity within 10 s; older activity is not seen; the board signal), the monitor with a fake tmux runner (the seen time is set on the second tick for the pane in front of a focused client, on each of the two servers, and for no other pane; a tmux error leaves every seen time as it was), and the session page (focused and visible with the output tab shown sets it after 2 s; a background tab or another tab of the page does not).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 038d2330b71ea9f48a497ea709fa391c7748af26 before printing the marker: Standards, Spec (fm-2a4.3) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- One extra tmux command per server per tick (`list-clients`), not one per session. Count the commands in a test.
- One nullable column `seen_at`; the migration is reversible, needs no backfill, and sits in its own file.
- Write the seen time only when it changes what a later reader would see: not on every tick for a pane Ryan keeps in front (say the rule you use; for example only when it is older than the session's last state change, or at most one time per minute).
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Keep the lock order of the existing monitor code.
- Check the terminal rule on real tmux in your scratch server: attach a client through a PTY, select a pane, and show the client's flags with and without focus; say in the report what tmux reports when focus events are off.
- Nothing shows on a page in this ticket; "Done" and "Mark as seen" are the next ticket.
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server today, if you need a real Claude there.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L seen-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=seen`, `TMPDIR=/private/tmp/seen/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4820` against a scratch dev database (`foreman_seen_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L seen-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. This ticket changes no page. Take one before and one after screenshot of the Sessions page and a session page to prove nothing changed. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.3 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.3.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 038d2330b71ea9f48a497ea709fa391c7748af26 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.3/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.3 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.3/report.md`. Then print SEEN DONE alone on the last line.
