You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/pins, branch feat/pins). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-2a4.1: Ryan can pin a session so it stays in a "Pinned" group at the top of the Sessions page, in the Tree view and the Grid view. With about 20 live sessions, the few he drives himself are mixed in with the rest; pins keep them on top. The pin is stored on the board.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.1.md` (the full ticket: what to build, data, acceptance) and its epic `tickets/fm-2a4.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-polish.md` and `docs/specs/sessions-polish.design.md` (the UI states table and the open review findings), and the mockup the ticket links.
- `lib/foreman/agent_session.ex`, `lib/foreman/agent_sessions.ex`, `lib/foreman/sessions_view.ex`, the Sessions page LiveView and its components under `lib/foreman_web/` (tree rows, grid cards, the "Waiting on you" strip, the Show ended switch), and their tests.

## Tickets
fm-2a4.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the context functions for pin and unpin (order by pin time; the pin ends 7 days after the session ended, with an injected clock), and LiveView tests for the group in Tree and Grid (pins, no pins, an ended pinned session, keyboard focus shows the button).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against a4fc36103a0aa81238db73711cf15b7d90c53399 before printing the marker: Standards, Spec (fm-2a4.1) and Risk (a migration on a shared table). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The pin button goes at the right end of the row beside Focus terminal, as an icon button with a tooltip and an accessible name; it shows on hover and on keyboard focus, and the row height stays the same. Do not put row actions under the badge (the mockup does; the design pack lists that as a finding to fix).
- Later tickets add Snooze and Mark as seen to the same row actions and a touch menu button: build the row-actions place so they fit, but add only Pin here.
- One nullable column `pinned_at`; the migration is reversible and needs no backfill. Another branch also adds columns to `agent_sessions`; keep your migration in its own file.
- Copy: the group title is "Pinned" with its count; the button is "Pin" or "Unpin".

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L pins-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=pins`, `TMPDIR=/private/tmp/pins/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4813` against a scratch dev database (`foreman_pins_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L pins-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 12 sessions (coordinators with builds, one ended) with none pinned, then two pinned, then a pinned ended session. States: no pins, two pins in Tree, two pins in Grid, hover or focus on a row showing the button, a pinned ended session. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900 and 820x1180, light and dark, before your change and after it. Look at each image: compare it with the mockup, and check that row heights do not change on hover. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.1 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.1.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against a4fc36103a0aa81238db73711cf15b7d90c53399 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.1 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.1/report.md`. Then print PINS DONE alone on the last line.
