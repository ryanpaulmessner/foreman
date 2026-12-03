You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/agent-reports, branch feat/agent-reports). A coordinator session (foreman) dispatched you and will read your output. This is round 2 of ticket fm-w7e.5: the feature is built, reviewed and committed on this branch (commit dd4b506). Since then other work merged into main, and this branch no longer merges cleanly. You bring it up to date. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Bring `feat/agent-reports` up to date with `origin/main` and make `foreman session report` fit what main now has. (1) Merge `origin/main` into this branch. One file conflicts: `lib/foreman/session_waiting.ex` (main changed it for the one typing function, `Foreman.PaneTyper`; this branch changed it for report-owned cards). Keep both behaviours. (2) main now has the CLI help table (`lib/foreman/cli_help.ex`) with a guard test that fails when a parser accepts a command or flag the table does not list: add `session report` with its flags (`--state`, `--kind`, `--seq`, `--started-at`, `--session`, `--json`), regenerate the reference in `docs/sessions/bb-cli.md` with `MIX_ENV=test mix foreman.cli.docs`. (3) main now has named CLI results (`kind`, `message`, `hint`) and command groups: `session report` is a not-queued command (group C): with no board answer it ends `unavailable`, nothing is written to the spool, and its exit code stays what group C has. Make it use those results and test it. (4) Run this branch's own tests and main's tests together.

## Read first
- `git log --oneline -8` and `git status` first. Then `/Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report.md` (what round 1 built, the command and stored interface).
- On `origin/main`: `lib/foreman/cli_help.ex` and `test/foreman/cli_help_test.exs` (the table and its guard), `lib/foreman/cli_transport.ex` (result kinds; the not-queued path), `lib/foreman/cli.ex` (exit codes by command group), `lib/foreman/pane_typer.ex` and how `lib/foreman/session_waiting.ex` uses it, `docs/specs/cli-truth.md` decision 4 (command groups).

## Tickets
fm-w7e.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the merged `session_waiting.ex` (the report-card tests of round 1 and main's typing tests all pass), the help guard and the three help forms for `session report`, and the CLI result for `session report` with no board (kind `unavailable`, not queued, group C exit code).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 467565e25d5802466a1e42e2c522888c6fcf90cc before printing the marker: Standards, Spec (fm-w7e.5) and Risk (a new board command that changes session status and opens cards). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- You may make ONE commit: the merge commit of `origin/main` into this branch, after the conflict is resolved and the code compiles. Leave your other changes uncommitted for the coordinator's review. No push.
- Do not change behaviour that round 1 built, except where main's interfaces require it. Say each such change in the report.
- A later branch (`feat/rule-card`) is stacked on this one; keep function names and arities that round 1 added.
- The test database needs main's migrations: run `MIX_ENV=test mix ecto.migrate`.
- Do not install the CLI. Never test against the live board on port 4747.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No pushes. One merge commit as described under Decisions; no other commit. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L agent-reports-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=agent-reports`, `TMPDIR=/private/tmp/agent-reports/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-w7e.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-w7e.5 --question "<question>" --text $'What: …\nPart of: fm-w7e, session status you can trust\nFrom: found while building fm-w7e.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-w7e.5.md` has a test or named evidence, cited as file:line in the report.
- `git merge-tree --write-tree origin/main HEAD` reports no conflict, the full suite has no new failing test names against main's list (run the full suite on a clean `origin/main` checkout state first: stash is not needed, use the failure list in `/Users/ryanmessner/dev/foreman/builds/fm-y8g.5/evidence/` as main's baseline and say so), and the report lists each file you changed and why.
- Touched suites green; `mix precommit` failures equal the base's (compare against 467565e25d5802466a1e42e2c522888c6fcf90cc with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report-r2.md: what changed in round 2, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.5 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report-r2.md`. Then print AGENT-REPORTS DONE alone on the last line.
