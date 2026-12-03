You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/status-decide, branch feat/status-decide). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-w7e.1: the session status decision as one pure function, proved by saved screens, plus `foreman session explain --file`. The board does not use it yet (that is the next ticket), so nothing on the board changes. Today the monitor decides working or idle from pane activity alone, which is often wrong; this function reads the terminal title and prompt rules first.

## Read first
- `AGENTS.md`; `tickets/fm-w7e.1.md` (the full ticket: what to build, interfaces, acceptance) and its epic `tickets/fm-w7e.md` (non-goals and ask-first boundaries).
- `docs/specs/session-status.md` (decisions 1, 2 and 9) and `docs/specs/session-status.design.md`.
- `lib/foreman/session_monitor.ex`, `lib/foreman/session_lifecycle.ex`, `lib/foreman/session_prompt.ex`, `lib/foreman/question_prompt.ex`, `lib/foreman/session_tmux.ex`, `lib/foreman/pane_capture.ex` (how the board reads panes and decides today), and `lib/foreman/cli.ex` for how a `session` subcommand is added.

## Tickets
fm-w7e.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the decision function (one test per signal and per order rule, table style), each prompt rule against its saved screens (match and no match), and the `session explain --file` command (text and `--json`).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 before printing the marker: Standards and Spec (fm-w7e.1). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The function is pure: no tmux call, no database call, no clock read (time comes in as input).
- Saved screens must be real. Start real `claude` sessions in your scratch tmux server in a scratch folder under /private/tmp and bring up each dialog there (a tool permission, a Bash permission, a question with options, plan approval; an MCP input request if you can make one, else say in the report that it is not covered and why). Capture with `tmux -L status-decide-scratch capture-pane`, and record the pane title and the Claude Code version with each screen. Keep these sessions short; they use Ryan's tokens. No text from Ryan's live sessions goes into a saved screen.
- The CLI is built from this repo, but do not install it. Run your worktree's CLI build for tests only.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L status-decide-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=status-decide`, `TMPDIR=/private/tmp/status-decide/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-w7e.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-w7e.1 --question "<question>" --text $'What: …\nPart of: fm-w7e, session status you can trust\nFrom: found while building fm-w7e.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-w7e.1.md` has a test or named evidence, cited as file:line in the report.
- Each rule has a saved screen that matches and one that does not, and the report lists each screen with how it was captured.
- Touched suites green; `mix precommit` failures equal the base's (compare against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.1 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.1/report.md`. Then print STATUS-DECIDE DONE alone on the last line.
