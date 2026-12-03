You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/cli-help, branch feat/cli-help). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-y8g.5: `foreman help`, `foreman help <command>` and `foreman <command> --help` print usage from one table of commands and flags that covers every parser in the CLI. Today the CLI has no help: agents guess flags, read skill files that drift, and get a bare "usage" line. A test keeps the table and the parsers in step, and `foreman help --check <file>...` finds unknown commands and flags in the `foreman ...` examples of Markdown files, so the skills cannot drift again.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.5.md` (the full ticket) and its epic `tickets/fm-y8g.md`.
- `docs/specs/cli-truth.md` (decision 8, and "Left to the builder": the human-readable layout of help is yours).
- Every parser: `lib/foreman/cli.ex`, `ticket_cli.ex`, `doc_cli.ex`, `adopt_cli.ex`, `answer_cli.ex`, `coordinator_cli.ex`, `session_explain_cli.ex`, and any other module that reads argv (search `OptionParser` and `argv` in `lib/`). `docs/sessions/bb-cli.md` (the CLI reference that gets a generated section).
- The exit code table from ticket 4 on this branch (`lib/foreman/cli.ex`), so `help` can print the codes for the commands that use them.

## Tickets
fm-y8g.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the table against each parser (a test fails when a parser accepts a flag the table does not list, or the table lists a flag no parser accepts; prove it by a mutation in each direction), the three help forms for every command (text output, exit 0, nothing sent to the board), the generated section in `docs/sessions/bb-cli.md` (a test fails when it is stale), and `help --check` on fixture Markdown files (known examples pass; an unknown command and an unknown flag each fail with file:line).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 72eb7e36b0a991c7af7f04a7a61e856c446b2da7 before printing the marker: Standards and Spec (fm-y8g.5), plus Risk (it changes a wire and output format that every agent reads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The parsers stay as lenient as today: this ticket adds help and checks, it does not make any command refuse input it takes now.
- `help` never calls the board and works with no token and no network.
- `help --check` exits 0 when every example is known and non-zero with one `file:line: <reason>` line per problem. It reads `foreman ...` examples in backticks and in code blocks; placeholders such as `<id>` and `…` are values, not errors. Run it on this repo's own docs and on a read-only copy of the foreman and dispatch skill files (`~/.agents/skills/foreman/SKILL.md`, `~/.agents/skills/dispatch/SKILL.md`: read only, never edit) and list what it finds in the report; fixing the skill files is another ticket.
- Each command's help shows: one line on what it does, its usage line, its flags with one line each, and for the card commands and `wait` the exit codes.
- Do not install the CLI. Never test against the live board on port 4747.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L cli-help-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=cli-help`, `TMPDIR=/private/tmp/cli-help/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.5 --question "<question>" --text $'What: …\nPart of: fm-y8g, a CLI that tells the truth\nFrom: found while building fm-y8g.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-y8g.5.md` has a test or named evidence, cited as file:line in the report.
- The generated machine doc in `docs/machines/` is regenerated and matches the code.
- The report lists every command in the table with its parser module, and the `help --check` findings for this repo's docs and for the two skill files.
- Touched suites green; `mix precommit` failures equal the base's (compare against 72eb7e36b0a991c7af7f04a7a61e856c446b2da7 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.5/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.5 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.5/report.md`. Then print CLI-HELP DONE alone on the last line.
