You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/pi-lookup, branch fix/pi-lookup-quiet-pane). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix two small bugs, with no page change.
1. fm-132: `AgentSessions.resumable?/1` for a Pi session looks only in `<session dir>/--<cwd>--/`. When `PI_CODING_AGENT_SESSION_DIR` is set, Pi stores the files flat as `<dir>/<time>_<id>.jsonl`, so the board says "The Pi session file is not available" for a session that can be resumed. Make the lookup also find the flat layout when the folder comes from that variable. Check every other place that builds a Pi session file path (resume command, fallback, tests) and keep them consistent.
2. fm-1gs: `test/foreman/session_output_observer_test.exs:93` ("a quiet pane goes working to idle") races a real tmux pane under load. Make the test wait until the pane shows 'started' (poll `capture-pane` with a short limit) before the first tick. Test change only; not a product bug.

## Read first
- `AGENTS.md`; `tickets/fm-132.md` and `tickets/fm-1gs.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-eww.5/report.md`, finding 3 (how the lookup failed with a real Pi).
- `lib/foreman/agent_sessions.ex` (`resumable?/1`, about line 291) and every caller; how Pi names its session files (read Pi's own files under the default session folder read-only, and its docs or source if installed; do not guess the flat file name pattern, prove it with a real Pi run in a scratch folder if you can do so with no cost beyond one short prompt, else from Pi's source).
- `test/foreman/session_output_observer_test.exs` and the helpers it uses for real tmux panes.

## Tickets
fm-132 and fm-1gs (files tracker). The coordinator claimed them. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: `resumable?/1` with a temp session folder in the default layout (`--<cwd>--/…<id>.jsonl`) and in the flat layout (`<time>_<id>.jsonl`), each found and each not found for another id; the flat layout is used only when the folder comes from the variable (pass the environment in, do not change the test process's real environment if a seam exists; if none exists, add a small one). For fm-1gs: run the changed test 20 times in a row, and 5 times while a second `mix test` run loads the machine; all pass.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 2757b36175d7fa807ed2930d59ac95ed90152f7b before printing the marker: Standards and Spec (fm-132, fm-1gs). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Build these two tickets only. No page, copy, machine or schema change. No migration.
- A session id that matches more than one flat file: use the newest; say so in the report if it can happen.
- The id is matched as a whole file-name part (`_<id>.jsonl` at the end), never as a loose substring, and never passed to a shell.
- Use `psql -X` in scripts.
- No visible browser window, for any check: headless only. This work needs no browser.
- Never send a real macOS notification from a test.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L pi-lookup-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=pi-lookup`, `TMPDIR=/private/tmp/pi-lookup/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None. This work changes no page. Start no preview server.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress <fm-132 or fm-1gs> "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-132 --question "<question>" --text $'What: …\nPart of: one-off bug fix\nFrom: found while building fm-132\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-132.md` and the fix in `tickets/fm-1gs.md` has a test or named evidence, cited as file:line in the report.
- The repeat-run counts for the fm-1gs test are in the report.
- Touched suites green; full-suite failures equal the base's (compare against 2757b36175d7fa807ed2930d59ac95ed90152f7b with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-132/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-132 --path /Users/ryanmessner/dev/foreman/builds/fm-132/report.md` and the same for fm-1gs. Then print PI-LOOKUP DONE alone on the last line.
