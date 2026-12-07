You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/live-leak, branch fix/test-live-leak). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Diagnose and fix fm-txy. Since the live board was updated today, a Pi build in a foreman worktree is marked ended (`end_reason` exited) on the live board 70 to 100 s after launch, while it still runs. For each case the live board holds an exit capture whose output is the real screen of the build pane. So `foreman session capture` ran with the build's own environment (TMUX, TMUX_PANE, FOREMAN_SESSION, the token file from the shell profile, the default FOREMAN_URL) and reached the live board. The suspect is something the build runs early: the base `mix test` run, or a preview step. Find the exact path, close it, and make it impossible for the test suite or a preview to reach the live board.

This will happen to you too: your own row on the live board may be marked ended when you run the suite. That is the bug, not a problem with your session; go on working. Do not try to repair your row on the live board.

## Read first
- `AGENTS.md`; `tickets/fm-txy.md` (the evidence).
- `lib/foreman/session_launch.ex` (the launch line, about line 200 to 220: `; foreman session capture; ` after the agent command, run through `exec "$SHELL" -ilc`), `lib/foreman/session_captures.ex` (`record_exit/1`), `lib/foreman/cli.ex` (`session_capture`, how it finds the pane and the session), `lib/foreman/agent_sessions.ex` (`resolve_asker/1`).
- `test/test_helper.exs`, `test/support/` (TestTmux), and the tests that start real tmux panes or run launch lines, shell lines or the escript (`grep -rn "System.cmd\|Port.open\|escript" test`). CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest are known to use real processes.

## Tickets
fm-txy (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `diagnosing-bugs`: reproduce first, then name the cause with evidence. A good trap: a tiny local HTTP listener on a scratch port that logs every request (path, action, session, pane) and answers like the board; run the suite with `FOREMAN_URL` set to it and your real TMUX variables in place, and see which test makes a `session_capture` call (and any other call). Then run that test alone to confirm.
- `tdd`: a failing test first for each fix (the leak guard, and `record_exit` if you change it).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 818ad5ac8d0830e746f7db5b0e259dabcb986063 before printing the marker: Standards, Spec (fm-txy) and Risk (the launch line and `record_exit` serve real sessions: a board-launched session must still save its exit capture and end). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Until you have the trap in place, run tests with `FOREMAN_URL=http://127.0.0.1:9` (a dead address) so they cannot reach the live board.
- The fix has two parts unless the diagnosis shows one is not needed (say why): (1) the suite and scratch panes it starts cannot reach a real board: set the board URL and token variables to safe values in `test/test_helper.exs` and in the environment given to any real pane or process a test starts, with a test that proves a call fails closed; (2) defence on the server: `record_exit` ends a row only when the request's pane and tmux server match the row's own.
- List every other live-board call the trap sees during a full suite run (asks, session state, hooks). Each one is part of this bug.
- Do not change what a real board-launched session does when its agent exits.
- No visible browser window, for any check: headless only. This work needs no browser.
- Never send a real macOS notification from a test.
- Do not run `pgrep -fl` or `ps -E` on agent processes. Use `ps -p <pid> -o pid=,lstart=,comm=`.
- Use `psql -X` in scripts. You may run read-only SELECTs on `foreman_dev` (tables `agent_sessions`, `session_captures`) to look at the evidence; never write to it.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L live-leak-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=live-leak`, `TMPDIR=/private/tmp/live-leak/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None. To prove the last acceptance line, start a scratch board on `PORT=4852` with `FOREMAN_ROLE=all` against a scratch dev database (`foreman_live_leak_preview`), its own `FOREMAN_CONFIG_DIR` in /private/tmp and token file, and a scratch tmux server (`tmux -L live-leak-scratch`) as both sockets; register a row for a scratch pane, run the full suite from that pane with the scratch board as `FOREMAN_URL`, and show the row is still live and has no exit capture (before the fix: ended). Stop your processes by PID and say so in the report.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-txy "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-txy --question "<question>" --text $'What: …\nPart of: one-off bug fix\nFrom: found while building fm-txy\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-txy.md` has a test or named evidence, cited as file:line in the report.
- The trap log of a full suite run after the fix shows no call at all.
- Touched suites green; full-suite failures equal the base's (compare against 818ad5ac8d0830e746f7db5b0e259dabcb986063 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-txy/report.md: the cause with evidence, every live-board call the suite made, what changed, tests, the scratch-board proof, review findings per axis, anything open, final gate output, every PID you started and stopped. Use the `foreman` skill's best-effort sender for `foreman report fm-txy --path /Users/ryanmessner/dev/foreman/builds/fm-txy/report.md`. Then print LIVE-LEAK DONE alone on the last line.
