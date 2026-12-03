You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/peek, branch feat/peek). A coordinator session (foreman) dispatched you and will read your output. This is round 2 of ticket fm-df9.2: a first builder built the peek panel (committed on this branch as a WIP commit) and is near its context limit. The worktree is in the middle of a merge of origin/main with three conflicted files. You finish the merge, do a polish round, and prepare the try-it. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Finish fm-df9.2, the peek panel. Three parts, in this order.

Part 1, the merge. `git status` shows a merge of `origin/main` in progress with conflicts in `assets/css/app.css`, `lib/foreman_web/live/sessions_live.ex` and `lib/foreman_web/session_grid.ex`. main gained pins (a pin button in the row actions, `lib/foreman_web/components/session_actions.ex`, a Pinned group), card snooze, the rule-made card, the message queue and the seen/status work. Resolve keeping both sides: the Peek button (the eye) sits in the same row-actions place as the pin button and Focus terminal, on tree rows, pinned rows and grid cards, and the row height stays the same. Commit the merge (this one commit is yours to make). Then run `MIX_ENV=test mix ecto.migrate` and the suites, and fix what the merge broke.

Part 2, polish, from the coordinator's look at the round 1 screenshots:
1. The panel header is four stacked lines and about 165 px tall, and Open page, Focus terminal and Close are bare text that does not read as buttons. Make it compact: line one has the state badge, the session name and, in soft text, its kind and "from <coordinator>"; the actions sit at the right end of that line as real buttons in the board's button style (Open page, Focus terminal), with Close as an icon button (x) with a tooltip and an accessible name. The status line (for example "1 card · 28 min ago", or "Ended 29 min ago. The pane closed.") is line two. At 820 and 390 the actions may wrap to their own line.
2. The first visible output line is cut in half under the header. The output area starts on a whole line and stays scrolled to the bottom.
3. The panel has a 1 px blue outline all around (a focus ring on the container). Remove it from the container; keep visible focus rings on the buttons inside.
4. A rule-made session-waiting card (now on main) has an "Asked by" name too: it opens the peek like other cards.

Part 3, the try-it for Ryan (see Browser checks).

## Read first
- First: `git status`, `git log --oneline -5`, and `/Users/ryanmessner/dev/foreman/builds/fm-df9.2/report.md` (what round 1 built, how a page opens the peek, the decision Ryan made on the reader rate: keep the existing immediate reads on reopen and retry).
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
- The reader rate is decided (Ryan, card fd0ac167: keep existing behavior). Do not ask again.
- Round 1's design stands: the `Foreman.Panels` machine, one `PeekLive` child in the layout, `ForemanWeb.Panels.button`. Change it only where the merge or the polish needs it.
- You may make ONE commit: the merge commit. Leave your other changes uncommitted. No push.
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
- No pushes. One merge commit as described; no other commit. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L peek-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=peek`, `TMPDIR=/private/tmp/peek/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
Preview as round 1: `PORT=4818`, database `foreman_peek_preview`, the scratch config in /private/tmp/peek, the scratch tmux server (`tmux -L peek-scratch`) as both sockets, stub `claude` and `pi` first on PATH, and `FOREMAN_SESSION=try-it-fm-df9.2` in its environment. Run `mix ecto.migrate` against the preview database after the merge. Seed as round 1 did (one pane that prints a line each second, one idle, one ended with a saved screen, one ended with none, one pending card asked by a live session), plus one pinned session. Retake the screenshots after the polish with `verify ui` at 1440x900, 820x1180 and 390x844, light and dark (peek live from a tree row with the pin and peek buttons both visible, from a grid card, over an open card with text in its box, ended with a saved screen, ended with none, tmux error, not found), and look at each. Then, for the try-it: leave the preview running, record its PID, and use the walkthrough skill to write /Users/ryanmessner/dev/foreman/builds/fm-df9.2/walkthrough.json (open Sessions, open a peek from a row and check the output changes, close it with Esc, open Needs you, type in the card's box, open the peek from the "Asked by" name, close it and check the text is still there, open the peek of the ended session); run `walkthrough record` against http://localhost:4818 with `--out /Users/ryanmessner/dev/foreman/builds/fm-df9.2/evidence/try-it`.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.2 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.2.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 7c8b91767470329ca6e1c748c6b8013a02504b2f with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.2/report-r2.md: what changed in round 2 (the merge resolution per file, the polish), the whole ticket's acceptance evidence, a "## Try it" block (PIDs, URL, walkthrough path, record command and result, video path, how to stop by PID), evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.2 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.2/report-r2.md`. Then print PEEK DONE alone on the last line with no space before it.
