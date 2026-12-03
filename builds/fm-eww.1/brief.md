You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/end-reason, branch feat/end-reason). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-eww.1: the board stores why a session ended (stopped, parked, exited, pane gone, restart) and the state it was in just before, and the ended session page's header says the reason. Today an ended row does not say why it ended. In this ticket "restart" is not detected yet (a later ticket does that): a vanished pane gets "pane gone".

## Read first
- `AGENTS.md`; `tickets/fm-eww.1.md` (the full ticket: what to build, interfaces, acceptance) and its epic `tickets/fm-eww.md` (non-goals and ask-first boundaries).
- `docs/specs/session-recovery.md` (decisions 1 and 9; decision 9 has the header copy) and `docs/specs/session-recovery.design.md`.
- `lib/foreman/agent_session.ex`, `lib/foreman/session_lifecycle.ex` and `docs/machines/session_lifecycle.md`, `lib/foreman/session_monitor.ex`, `lib/foreman/session_controls.ex`, `lib/foreman/sessions.ex`, `lib/foreman_web/live/session_live.ex` (the ended header), and their tests.

## Tickets
fm-eww.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the lifecycle (each end event stores its reason and the state before it; with a fake tmux runner for pane gone and agent exit), and a LiveView test of the ended header for each reason and for a row with no reason.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 before printing the marker: Standards and Spec (fm-eww.1), plus Risk (a migration on a shared table). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Spec decision 1 says an agent that exits by itself ends its session at once with the reason "exited"; if the full change to that behaviour is larger than this ticket (today the row stays live on the "press enter" line), store the reason where the row ends today and say in the report what is left.
- The migration is reversible and needs no backfill; old rows keep today's header text.
- Use the shared human time format for "Ended 5 min ago".

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L end-reason-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=end-reason`, `TMPDIR=/private/tmp/end-reason/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4811` against a scratch dev database (`foreman_end_reason_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L end-reason-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed one ended session per reason and one old row with no reason. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900 and 820x1180, light and dark: the ended session page before your change, then one per reason after it. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.1 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.1.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of the ended page for each reason at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.1 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.1/report.md`. Then print END-REASON DONE alone on the last line.
