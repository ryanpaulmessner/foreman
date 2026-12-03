You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/status-line, branch feat/status-line). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-w7e.4: the status line says which signal decided a session's status, and `foreman session explain <name>` explains a live session. The board now takes the status from the screen, from agent reports, or from the old activity rule, and Ryan cannot see which. When a status looks wrong he has no way to find out why. After this ticket the status line on the session page and on the Sessions rows ends with its evidence (for example "Permission prompt · 2 min ago · seen on screen"), the Idle badge gets a neutral fill, and one command prints the status, the signal, the rule and the screen lines the rule read.

## Read first
- `AGENTS.md`; `tickets/fm-w7e.4.md` (the full ticket) and its epic `tickets/fm-w7e.md` (non-goals and ask-first boundaries).
- `docs/specs/session-status.md` and `docs/specs/session-status.design.md`. Mockup links in the ticket may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- IMPORTANT: the ticket was written before the signal changed. The terminal title is no longer a signal for idle or working in tmux. Read `docs/specs/session-status.md`, section "Change on 2026-12-03" and the UI states table as they are now: the evidence words are "screen" where the ticket says "terminal title" ("Working · [Round N ·] for <time> · screen", "Idle · for <time> · screen"). The stored signal names are report, rule, screen, title and activity.
- On main: `lib/foreman/session_status.ex`, `session_status_rules.ex`, `session_status_observer.ex`, `lib/foreman/agent_sessions.ex` (the stored `status_signal`, `status_rule`, the report columns), `lib/foreman/session_explain_cli.ex` (the offline `--file` form) and `lib/foreman/cli_help.ex` (the help table and its guard test: add the live form there), `lib/foreman_web/session_state.ex` (the shared badge and status line), the Sessions and session LiveViews, the rule-made card (`lib/foreman/session_waiting.ex`, the open card component: its next-step panel), and the reports in `/Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md`, `fm-w7e.3/report.md` and `fm-w7e.5/report.md`.

## Tickets
fm-w7e.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the status line text per signal (LiveView tests on the session page and a Sessions tree row: rule matched, screen working, screen idle, agent report, activity rule, the pane could not be read, a dead session with no evidence part), the Idle badge fill (a class test), and the CLI (`session explain <name>` asks the board for a live session's status, signal, rule id, title and the lines the rule read, in text and `--json`; not queued when the board is down; in the help table).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 2f9da57d55bc178f79cdf2fb51ee986cf39e16a9 before printing the marker: Standards, Spec (fm-w7e.4) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Copy comes from the spec's UI states table as it is now (with "screen"); the ticket's "terminal title" lines are superseded.
- The rule-made card's panel is already built (the card shows the dialog text and Focus terminal); do not change it. Check only that the session page's next-step panel for such a session says the same two lines and has the one Focus terminal button.
- `session explain <name>` needs the board to read the pane; it is a read: it never changes status, never queues, and a board that does not answer gives the named result the CLI has for reads.
- The pin, peek and Done work touch the same rows; keep your row change to the status line text.
- No lifecycle change and no monitor change.
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server today, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L status-line-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=status-line`, `TMPDIR=/private/tmp/status-line/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4824` against a scratch dev database (`foreman_status_line_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L status-line-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed sessions whose status comes from each signal (rule waiting for a permission and a question, screen working, screen idle, report, activity, a pane the board cannot read, an ended one). States: the Sessions tree and grid with these rows, and the session page of each. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-w7e.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-w7e.4 --question "<question>" --text $'What: …\nPart of: fm-w7e, session status you can trust\nFrom: found while building fm-w7e.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-w7e.4.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 2f9da57d55bc178f79cdf2fb51ee986cf39e16a9 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.4/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.4 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.4/report.md`. Then print STATUS-LINE DONE alone on the last line.
