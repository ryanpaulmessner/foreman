You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/peek, branch feat/peek). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-df9.2: the peek panel. Ryan can look at any session's live output without leaving the page he is on. To see what a session does today, he opens its page (and loses his place in Needs you or the tree) or goes to the terminal, many times an hour. The peek is one panel on the right that shows a session's header and its output over the current page; it opens from a Peek button on each tree row, grid card and "Waiting on you" strip row, and from the session name in a card's "Asked by" line. It uses the shared pane reader from the ticket before this one (already on this branch).

## Read first
- `AGENTS.md`; `tickets/fm-df9.2.md` (the full ticket) and its epic `tickets/fm-df9.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-navigation.md` and `docs/specs/sessions-navigation.design.md`.
- The mockup https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA may not be reachable for you; then the spec's UI states table and the design pack's findings are the reference.
- On this branch: `lib/foreman_web/pane_reader.ex` (the shared helper) and `/Users/ryanmessner/dev/foreman/builds/fm-df9.1/report.md`, section "How the peek uses the helper".
- `lib/foreman_web/live/session_live.ex` (the output tab, the ended header, Focus terminal and its on and off states), `lib/foreman_web/live/sessions_live.ex`, `lib/foreman_web/session_grid.ex`, `lib/foreman_web/components/session_actions.ex` if it exists on this base, the Needs you LiveView and the open card's "Asked by" line, the layouts (where a panel that every page can open must live), `lib/foreman/notification_permission.ex` (a `Foreman.Fsm` machine sent to the browser as data: the pattern for the panel machine), and their tests.

## Tickets
fm-df9.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the panel machine (`Foreman.Fsm`; the states "page only" and "peek open" and their events), LiveView tests for each peek state (loading, live, tmux error, ended with a saved screen, ended with none, session not found), the reader (a pane is read only while the peek is open and the tab is visible; a second peek replaces the first; no Peek button for a session on its own page), the `peek=<id>` address on Sessions and Needs you (reload keeps it, Back closes it), and the card's text box content kept when a peek opens and closes over it.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 7c8b91767470329ca6e1c748c6b8013a02504b2f before printing the marker: Standards, Spec (fm-df9.2) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The peek has its own process on the board, so a page does not need to know about it; every page can open it. Say in the report how a page opens it.
- Header: the state badge and status line (the shared component as it exists on this base), name and kind, "from <coordinator>" for a build, then Open page, Focus terminal (same on and off states as on the session page) and Close.
- The Peek button is an icon button (the eye) beside Focus terminal with a tooltip and an accessible name; the pair does not make a row taller. Main now has a pin button in the same place on another branch that is merged: after your work is committed the coordinator merges main in, so keep your row change small and in the same row-actions place.
- On a card, the session name in "Asked by" opens the peek (it is a link to the session page today; Open page in the peek takes that role). A card with an unknown source has no peek.
- Closes with Esc, Close or a click outside; going to another page closes it. The full key table, the highlight, the picker and the key list are later tickets: build only Esc for the peek here, in a way the later key handler can take over.
- At 820 the panel covers the full content area and leaves the nav usable or clearly inert. Phone width is out of scope for the spec, but the page must not break at 390.
- No typing into a session from the peek. No pane read faster than one time per second, and none for a peek that is not open.
- The panel keeps focus inside while open and gives it back to the control that opened it.
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server today, if you need a real Claude there.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L peek-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=peek`, `TMPDIR=/private/tmp/peek/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4818` against a scratch dev database (`foreman_peek_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L peek-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 10 sessions in the scratch tmux server: one whose pane prints a line each second, one idle, one ended with a saved screen, one ended with none, and one pending card asked by a live session. States: peek live from a tree row, from a grid card and from the "Asked by" name on an open card (with text typed in the card's box, still there after close), peek loading, tmux error, ended with a saved screen, ended with none, not found (a stale peek id in the address). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.2 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.2.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 7c8b91767470329ca6e1c748c6b8013a02504b2f with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.2/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.2 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.2/report.md`. Then print PEEK DONE alone on the last line.
