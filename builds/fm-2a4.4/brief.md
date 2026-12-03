You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/done-mark, branch feat/done-mark). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-2a4.4: the Sessions pages show "Done" for a session that finished and that Ryan has not looked at yet. Today an idle session that just finished looks the same as one that has been idle all day, so with about 20 sessions he walks the terminals to find new results. "Done" is idle plus two stored times: the finish time is later than the seen time. The seen time comes from the ticket before this one (already on this branch: terminal focus, the output tab, and a manual mark). The mark goes away when he looks.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.4.md` (the full ticket: the finish rules, where Done shows, the row actions, acceptance) and its epic `tickets/fm-2a4.md`.
- `docs/specs/sessions-polish.md` (decisions 1, 2 and 3, the UI states table) and `docs/specs/sessions-polish.design.md` (the Done chart, the rules, and the open review findings). The mockup https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb may not be reachable for you.
- On this branch from the seen ticket: `lib/foreman/session_seen.ex`, `session_seen_observer.ex`, `agent_sessions.ex` (`mark_seen/2`), and `/Users/ryanmessner/dev/foreman/builds/fm-2a4.3/report.md`.
- On main: `lib/foreman/session_status_observer.ex` and `agent_sessions.ex` (`observe_status`: where working goes to idle), `lib/foreman/session_lifecycle.ex`, `lib/foreman/session_resume.ex` (a resume), `lib/foreman_web/live/sessions_live.ex`, `lib/foreman_web/session_grid.ex`, `lib/foreman_web/components/session_actions.ex` (the row actions with the pin button), `lib/foreman_web/session_state.ex` (the badge and status line), `lib/foreman_web/live/session_live.ex`, the "Waiting on you" strip, the folded coordinator rows and where the browser remembers folds, and their tests.

## Tickets
fm-2a4.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the finish time with the fake tmux runner (set on working to idle; with the pane in front of a focused client the seen time is set too and the session is Idle, not Done; the first idle after a resume is not a finish; a launch with a task is; waiting on a question to idle with no work in between keeps the old finish time), the label rule (Waiting on you, In review, Done, Working, Idle) and the counts, Mark as seen and Mark as not seen, the folded coordinator counts and its opening by itself, and LiveView tests for every Sessions state in the ticket, in Tree and Grid.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 1c07528ba433ada032ea944710d19e851ec84780 before printing the marker: Standards, Spec (fm-2a4.4) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- No lifecycle state is added: Done is the idle state plus `finished_at` later than `seen_at`. One nullable column `finished_at`; the migration is reversible, needs no backfill, and sits in its own file. Old sessions show no Done after the migration.
- Which label shows: Waiting on you, then In review, then Done, then Working, then Idle. The tree's order does not change; the grid sorts Done after Waiting. Counts count the label that shows.
- The row actions go beside the pin button and Focus terminal (the row-actions place the pins ticket made): Mark as seen on a Done row, Mark as not seen on an Idle row, each an icon button with a tooltip and an accessible name; the row height stays the same. Snooze is a later ticket.
- The strip becomes two groups, "Waiting on you <n>" and "Done <m>". A folded coordinator shows "<n> waiting · <m> done" for its builds and opens by itself when one of its builds starts to wait on Ryan; this one event overrides the fold the browser remembers.
- The Done badge needs its own look in both themes that reads as "new result", different from Working, Idle and Waiting; use the board's existing badge component and tokens.
- The seen ticket writes `seen_at` only when it is nil or older than `state_at`. Check that this still clears Done in every case (a session that finishes two times while its pane stays in front), and fix the write rule here if it does not.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Set `finished_at` in the same row update that moves the state; add no second write.
- Real check in your scratch tmux server with a real Claude (Ryan allowed the workspace trust prompt for scratch folders under /private/tmp today): a turn that ends while no client shows the pane gives Done within 10 s; attaching a client to that pane through a PTY with focus clears it within two ticks; a turn that ends while the pane is in front never shows Done.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L done-mark-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=done-mark`, `TMPDIR=/private/tmp/done-mark/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4821` against a scratch dev database (`foreman_done_mark_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L done-mark-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 14 sessions: coordinators with builds; two Done (one coordinator, one build), one Waiting on you, one In review, several Working and Idle, one pinned and Done, one folded coordinator with a waiting build and two done builds. States: Tree and Grid with Done rows and the two-group strip, a row with keyboard focus showing Mark as seen, an Idle row showing Mark as not seen, the folded coordinator with its counts, the session page of a Done session, and the page with nothing Done (no Done group). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before your change and after it. Look at each image: the Done badge must be easy to find at a glance among 14 rows. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.4 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.4.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 1c07528ba433ada032ea944710d19e851ec84780 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.4 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md`. Then print DONE-MARK DONE alone on the last line.
