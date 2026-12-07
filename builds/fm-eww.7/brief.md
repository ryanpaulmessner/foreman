You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/recovery-fixes, branch fix/recovery-followups). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix three bugs that the real restart check found in the epic "session recovery", in one branch:
1. fm-eww.7: a Pi build resumed while its coordinator is live must open in that coordinator's window (spec decision 20), also when the board started the coordinator (its row has no pane id today).
2. fm-eww.6: a session that ended in a restart keeps its old pane id, so the single Resume can refuse with "Its old pane is still open". Clear the id when the session ends in a restart.
3. fm-eww.8: the restart banner shows "claude · model unknown" for a main coordinator the board started. Show its model, or leave the model text out when it is not known.


## Read first
- `AGENTS.md`; `tickets/fm-eww.7.md`, `tickets/fm-eww.6.md`, `tickets/fm-eww.8.md`, the epic `tickets/fm-eww.md`; `docs/specs/session-recovery.md` (decision 20 and the ask-first boundaries).
- `/Users/ryanmessner/dev/foreman/builds/fm-eww.5/report.md` (findings 2 and 4, with the cause of each) and `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/report.md` ("Other open items", and its "Try it" setup with stub agents on a scratch socket).
- `SessionLaunch.parent_pane/2`, `Sessions.launch_coordinator`, `AgentSessions.sync_planning/2`, `AgentSessions.end_in_restart/2`, `AgentSessions.forget_restart_pane/1`, `planning_fields/2`, and the banner row markup.


## Tickets
fm-eww.7, fm-eww.6 and fm-eww.8 (files tracker). The coordinator claimed them. Do not create or close tickets; report new work in your report.


## Skills
- `tdd` at these seams: a coordinator row made by the board launch path (not a seeded pane id) and a Pi build resumed under it opens in the coordinator's window, on a scratch tmux server with stub agents; the single Resume and the banner Resume both; a coordinator that is not live keeps today's placement; a session ended by a restart has no stored pane id, and the single Resume starts it when a new pane has the same id; the banner row text for a known and an unknown model.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against f7c2a80e21efb6292e1b4f20701c7ea1c2b7372e before printing the marker: Standards, Spec (the three tickets) and Risk (where a real agent pane opens; a write to the session row). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.


## Decisions already made
- The spec is approved by Ryan. fm-eww.7 makes decision 20 true for a board-started coordinator; it does not change where a pane opens in any other case. If the fix needs a change to another placement rule, ask on a card first.
- Prefer finding the live coordinator's pane at resume time (for example by its `@foreman-session` tag on the board's tmux server) over a new stored field. If the board socket and the default socket are different servers, a build cannot share a window with a coordinator on the other server: keep today's placement there and say so in the report.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Add no second write to the session row in the status tick.
- Stateful behaviour stays on declared `Foreman.Fsm` machines. A migration, if you need one, is reversible and safe while the old code serves pages.
- In tests and the preview, a resume never starts a real `claude` or `pi`: stubs first on PATH, on your own scratch tmux server only.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright).
- Never send a real macOS notification from a test or a preview.
- Use `psql -X` in scripts.


## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L recovery-fixes-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=recovery-fixes`, `TMPDIR=/private/tmp/recovery-fixes/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. The only page change is the model text in a banner row (fm-eww.8). Start this worktree's server on `PORT=4840` against a scratch dev database (`foreman_recovery_fixes_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L recovery-fixes-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH (reuse the fm-eww.4 try-it setup). Seed a banner with a board-started main coordinator, an epic coordinator with a model and a Pi build. Take `verify ui` screenshots of the banner at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after; look at each image. Show the placement fix with a real run on the scratch server (stub agents): the pane list before and after a Resume. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-eww.7/walkthrough.json` (short: the banner row text, then Resume), record it headless, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.


## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.7 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.7 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.7\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.7.md`, `tickets/fm-eww.6.md` and `tickets/fm-eww.8.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against f7c2a80e21efb6292e1b4f20701c7ea1c2b7372e with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.7/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.7 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.7/report.md`. Then print RECOVERY-FIXES DONE alone on the last line.
