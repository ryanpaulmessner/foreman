You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/rule-card, branch feat/rule-card). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-w7e.3: when the board sees a prompt on a Claude session's screen (a permission dialog or a question with options) and the session has no open card, it makes a card in Needs you, so Ryan is told without looking at the Sessions page. Ryan chose this on a card ("Make a card"). Today only sessions the board launched get such a card, from their hooks; a Claude started by hand in tmux stops at a dialog and nothing tells Ryan. The card has a Focus terminal action and no answer box, and it closes by itself when the prompt is gone for two reads.

## Read first
- `AGENTS.md`; `tickets/fm-w7e.3.md` (the full ticket) and its epic `tickets/fm-w7e.md`.
- `docs/specs/session-status.md` (decision 4, the change section of 2026-12-03, the state table and rules, the UI states) and `docs/specs/session-status.design.md`.
- On this branch: `lib/foreman/session_status_observer.ex` and `lib/foreman/agent_sessions.ex` (`observe_status`: the waiting signal, the rule id, the two-read clear) from the monitor ticket, with its report `/Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md`; `lib/foreman/session_report.ex` and `lib/foreman/session_waiting.ex` from the agent reports ticket, with its report `/Users/ryanmessner/dev/foreman/builds/fm-w7e.5/report.md` (report-owned cards, how they are reused and closed).
- `lib/foreman/waiting_card.ex`, `lib/foreman/session_hooks.ex`, the external-card reconcile in `lib/foreman/session_waiting.ex` (the whole-screen digest), `lib/foreman/card_panel.ex` and the Needs you card components for session-waiting cards, `lib/foreman/os_notifications.ex`, and their tests.

## Tickets
fm-w7e.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the monitor with the fake tmux runner (a rule match with no open card opens one card with pane, pid and rule id; a second read opens no second card; two reads without the match close it; a session on the board's own server gets no rule card; a row with no project and ticket gets no card and still shows Waiting on you; the external-card reconcile skips rule cards), a session that has a hook card or a report card already (no rule card), and LiveView tests for the card (Focus terminal, no answer box, its copy).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against dd4b5066cf5cccd79fbbfa3f4640ccd58312daed before printing the marker: Standards, Spec (fm-w7e.3) and Risk (a migration on a shared table, and the process every session status depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- One card per waiting session: a hook card, a report card and a rule card are the same kind for the same reason; when one is open, no other is made. Say in the report how the three sources meet.
- The reason is the one the hooks use: `permission` for a permission dialog, `input` for a question with options. The card facts carry the rule id.
- The card closes when its rule has not matched for two reads in a row. It never uses the whole-screen digest.
- The card shows Focus terminal and no answer box. Use the existing session-waiting card layout and copy where they fit; new copy follows the spec's UI states table.
- The lifecycle machine does not change. The Request machine is used as it is.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Opening a card from the monitor takes the project lock; keep the lock order the code has (say what it is in the report) and never hold the session row lock while taking a project lock if the existing code does not.
- Real Claude proof in your scratch tmux server only (Ryan allowed the workspace trust prompt for scratch folders under /private/tmp today): a real Claude stopped at a Bash permission dialog gets one card within 5 s, and the card closes within 10 s after the dialog is answered in the terminal.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L rule-card-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=rule-card`, `TMPDIR=/private/tmp/rule-card/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4816` against a scratch dev database (`foreman_rule_card_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L rule-card-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH (the real-Claude proof uses the installed executable by its full path). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900 and 820x1180, light and dark: Needs you with a rule-made permission card open, the same for a question card, the Sessions page with that session, and its session page. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-w7e.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-w7e.3 --question "<question>" --text $'What: …\nPart of: fm-w7e, session status you can trust\nFrom: found while building fm-w7e.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-w7e.3.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of the rule-made card (permission and question) and the session at both widths and themes, each looked at, with paths in the report.
- The real-Claude log with the times for card open and card close.
- Touched suites green; `mix precommit` failures equal the base's (compare against dd4b5066cf5cccd79fbbfa3f4640ccd58312daed with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.3/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.3 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.3/report.md`. Then print RULE-CARD DONE alone on the last line.
