You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/agent-reports, branch feat/agent-reports). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-w7e.5: the board takes status reports from an agent. The screen tells the board the status of a Claude session (fm-w7e.2, on this branch), but a Pi build has no such screen rules, and a program can know its own state better than a screen read. After this ticket an agent runs `foreman session report --state working|idle|waiting [--kind question|permission|usage_limit] --seq <n>`, the board stores it, and the report is signal 1 of the status decision. A waiting report opens the same card as today's `ask session_waiting`; a later working or idle report closes it.

## Read first
- `AGENTS.md`; `tickets/fm-w7e.5.md` (the full ticket) and its epic `tickets/fm-w7e.md`.
- `docs/specs/session-status.md` (decision 1 with its change section of 2026-12-03, decision 5, the state table and rules) and `docs/specs/session-status.design.md`. Where the ticket says "the pane's title or activity mark changes", read "the screen or the activity mark changes": the title is no longer a signal.
- On this branch from fm-w7e.2: `lib/foreman/session_status.ex` (the `report` input and `fresh_report?`), `lib/foreman/session_status_observer.ex` (a report yields after two conflicting reads), `lib/foreman/agent_sessions.ex` (`observe_status`, the report columns, the capture-to-commit guard), and the report `/Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md` (stored fields and values, for example `waiting.permission`).
- Today's waiting cards: `lib/foreman/session_waiting.ex`, `lib/foreman/waiting_card.ex`, the `ask session_waiting` path in `lib/foreman/cli.ex` and the board's command handler, `lib/foreman/session_hooks.ex`. The CLI's not-queued group in `docs/specs/cli-truth.md` (decision 4, group C).

## Tickets
fm-w7e.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the report command in the CLI (flags, the session found by its registered name, not queued when the board is down), the board handler (stores state, counter and time; a lower or equal counter is ignored; an unknown session is refused), the decision with a stored report (signal 1; it yields after two conflicting reads; a new counter wins again), and the card (a waiting report opens the same card as `ask session_waiting` for that reason; a working or idle report closes it; no second card when one is open).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 467565e25d5802466a1e42e2c522888c6fcf90cc before printing the marker: Standards, Spec (fm-w7e.5) and Risk (a new board command that changes session status and opens cards). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The lifecycle machine does not change: a report fires its existing events (`output_changed`, `quiet`, `permission_prompt`, `asked`, `usage_limit`, `prompt_cleared`, `last_card_closed`), as the observer does for screen signals.
- The session is found by its registered name (`FOREMAN_SESSION`), so it works for a build in its own window and for a build in a pane of its coordinator's window. A report for a name with no live session is refused with a clear reason.
- A report is a not-queued command: with no board answer nothing is written to the spool and the command says so. On this branch the CLI does not yet have the named results of the other epic; use the result shape that exists here.
- Counters: the board ignores a report whose counter is not higher than the stored one for that session. A resumed session may start its counter again: say how the board tells a restart from a stale report (for example the report carries the agent's start time or the session row's registration), and test it.
- The rule-made card for sessions with no report is another ticket (fm-w7e.3). The Pi extension that sends reports is in the skills repo (its own ticket): do not touch ~/dev/utils/skills.
- Do not install the CLI. Never test against the live board on port 4747.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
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
- The report has: the command line and its flags, the stored values, the events fired per reported state, and the card rule, each with its test, for the tickets that build on them.
- Touched suites green; `mix precommit` failures equal the base's (compare against 467565e25d5802466a1e42e2c522888c6fcf90cc with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.5 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report.md`. Then print AGENT-REPORTS DONE alone on the last line.
