You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/cli-results, branch feat/cli-results). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-y8g.1: the CLI's delivery machine tells "not sent" from "sent, no answer", and every board command ends with one named result kind. Today a reply timeout prints "foreman and spool unavailable; event not saved" while the board did save the event; agents then retry or give up wrongly. No exit code changes in this ticket.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.1.md` (the full ticket: what to build, interfaces, acceptance) and its epic `tickets/fm-y8g.md` (non-goals and ask-first boundaries).
- `docs/specs/cli-truth.md` (decisions 1, 2 and 4) and `docs/specs/cli-truth.design.md`.
- `lib/foreman/delivery_machine.ex` and `docs/machines/delivery_machine.md`, `lib/foreman/cli_transport.ex`, `lib/foreman/spool.ex`, `lib/foreman/spool_machine.ex`, `lib/foreman/cli.ex`, and the existing transport and CLI tests.

## Tickets
fm-y8g.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the delivery machine (one test per transition in the ticket's diagram), the transport with a fake board and a fake spool (one test per acceptance row), and the CLI output shape (JSON keys and the stderr lines).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 before printing the marker: Standards and Spec (fm-y8g.1), plus Risk (it changes a wire and output format that every agent reads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Keep the old `warning` key with the same text as `message`, and keep every exit code as it is today; a test must prove both. The skills that read CLI output change in a later ticket.
- Do not install the CLI (`~/.local/bin/foreman` stays as it is). Tests run your worktree's build against a fake board; never against the live board on port 4747.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L cli-results-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=cli-results`, `TMPDIR=/private/tmp/cli-results/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.1 --question "<question>" --text $'What: …\nPart of: fm-y8g, a CLI that tells the truth\nFrom: found while building fm-y8g.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-y8g.1.md` has a test or named evidence, cited as file:line in the report.
- The generated machine doc in `docs/machines/` is regenerated and matches the code.
- Touched suites green; `mix precommit` failures equal the base's (compare against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.1 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.1/report.md`. Then print CLI-RESULTS DONE alone on the last line.
