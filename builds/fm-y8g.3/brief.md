You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/cli-token, branch feat/cli-token). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-y8g.3: the CLI names token problems and two HTTP statuses. Today a shell with no board token (every non-interactive shell on this machine) prints "foreman unavailable", which sends agents to check a board that is up. After this ticket: no token path or an unreadable token file gives `token_missing` (the message names `FOREMAN_TOKEN_FILE`, never the path's content or the token); a 401 or 403 gives `token_rejected`; a 413 gives `too_large`. Spool behaviour stays as it is; only the kind, the message and the hint change.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.3.md` (the full ticket), its epic `tickets/fm-y8g.md`, and the old bug `tickets/fm-ua3.16.md`.
- `docs/specs/cli-truth.md` (decision 1, the token rows and the paragraph under the table; decision 2 for the output shape) and `docs/specs/cli-truth.design.md`.
- From fm-y8g.1 and fm-y8g.2, on this branch: `lib/foreman/cli_transport.ex` (`classify`, `http`, `result`, and the group A confirm path), `lib/foreman/delivery_machine.ex`, `test/foreman/cli_results_test.exs`, `test/foreman/cli_confirmation_test.exs`, and the reports in `/Users/ryanmessner/dev/foreman/builds/fm-y8g.1/` and `fm-y8g.2/`.
- `lib/foreman/agent_token.ex` for how the token is found.

## Tickets
fm-y8g.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the transport with a fake board and a fake spool (one test per acceptance line: no token path, unreadable file, 401, 403, 413, board down), the CLI output shape for the three new kinds (JSON and stderr lines), and one test that no output or log line ever holds the token or the file content.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against b65ea67a147808dc760624cf01774467b050cf4f before printing the marker: Standards and Spec (fm-y8g.3), plus Risk (it changes a wire and output format that every agent reads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- A 401, 403 or 413 answer is a final answer for the confirm path of fm-y8g.2: do not resend it. Say in the report how each of the three behaves for a group A command.
- Keep today's spool behaviour for all three (the write is queued when the spool works); the message says if the write was queued.
- Never print the token, the token file's content, or more of the path than the variable name `FOREMAN_TOKEN_FILE`.
- No exit code changes in this ticket (that is fm-y8g.4). Keep the `warning` key.
- Do not install the CLI. Never test against the live board on port 4747. Do not read, move or change Ryan's real token file or shell config; tests use their own files under your TMPDIR.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L cli-token-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=cli-token`, `TMPDIR=/private/tmp/cli-token/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.3 --question "<question>" --text $'What: …\nPart of: fm-y8g, a CLI that tells the truth\nFrom: found while building fm-y8g.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-y8g.3.md` has a test or named evidence, cited as file:line in the report.
- The generated machine doc in `docs/machines/` is regenerated and matches the code.
- The report has a table: case, kind, message, hint, queued or not, with the test that proves each row.
- Touched suites green; `mix precommit` failures equal the base's (compare against b65ea67a147808dc760624cf01774467b050cf4f with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.3/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.3 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.3/report.md`. Then print CLI-TOKEN DONE alone on the last line.
