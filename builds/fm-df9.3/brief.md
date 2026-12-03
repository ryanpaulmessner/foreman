You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/keys, branch feat/keys). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-df9.3: keyboard keys for the board. The board has no keys today, so every move is a mouse move. After this ticket: j and k move a visible highlight through the Sessions tree and grid and the Needs you list, Enter opens the highlighted row, Space opens its peek, n goes to the next pending card, g and a letter goes to a page, ? shows a list of the keys, and Esc closes the panel on top. A key never does anything while Ryan types in a text box (Esc is the one exception). The peek panel and its panel machine are on this branch from the ticket before this one.

## Read first
- `AGENTS.md`; `tickets/fm-df9.3.md` (the full ticket) and its epic `tickets/fm-df9.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-navigation.md` and `docs/specs/sessions-navigation.design.md`. Mockup links in the ticket may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- On this branch: `lib/foreman/panels.ex` and `docs/machines/panels.md` (the panel machine with page only and peek open), `lib/foreman_web/panels.ex`, `assets/js/panels.js` (Esc, focus containment), `lib/foreman_web/live/peek_live.ex`, and `/Users/ryanmessner/dev/foreman/builds/fm-df9.2/report-r2.md` (how a page opens the peek).
- `lib/foreman/notification_permission.ex` (a `Foreman.Fsm` machine sent to the browser as data: the pattern for the key table), `assets/js/app.js`, the layouts, the Sessions LiveView (tree, grid, folded rows, the Pinned group, the Waiting on you strip), the Needs you LiveView (the list, the open card, the document panel that listens for every Esc on the page), the request drawer and the ticket sheets (the component library's own sheets), and their tests. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## Tickets
fm-df9.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the key table as data with an Elixir test (every key of the spec's table; a test fails when a key is in the handler's table and not in the ? list), the panel machine (the key list open states, alone and over a peek), LiveView tests for the highlight order (the order drawn; folded rows and hidden groups skipped; Tree, Grid and Needs you), n (two pending cards open one after the other, then the first again; none does nothing), each g key, and a browser check script for what LiveView tests cannot prove (keys typed in a card's text box, in Send message and in a search box type their letter; Esc order with the request drawer, a ticket sheet, the Needs you document panel and a peek; focus).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 48459de1f6004193d8fb24129ca949ad6b9d75e2 before printing the marker: Standards, Spec (fm-df9.3) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- One key table on the board side and one small handler in the page script that applies it. Keys act only when no text box, select or editable area has focus and no Ctrl, Alt or Cmd key is down. Esc also works from inside a text box.
- The key table of this ticket: j, k, Enter, Space, n (cards only: the Done part is a later ticket), g then n s a i w p (Needs you, Sessions, Answers, Initiatives, This week, Pull requests), ?, Esc. The picker keys (/ and Cmd+K) are the next ticket: leave room in the table, do not bind them.
- The highlight is a 2 px outline in the primary colour on one row; it starts on the first row when j is pressed; closing a panel leaves it where it was. It must read in both themes.
- Esc order: one Esc closes one thing, the one on top. The library's sheets keep their own handling and go first when one is open. Change the Needs you document panel to take part in the same order.
- The key list: title "Keys", the table in two columns, and the line "Esc closes this. Keys do nothing while you type in a box." It is made from the same table as the handler.
- No key chord beyond the spec, and no key that acts while a text box has focus: both are ask-first boundaries.
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server today, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L keys-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=keys`, `TMPDIR=/private/tmp/keys/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4823` against a scratch dev database (`foreman_keys_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L keys-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 12 sessions (coordinators with builds, one folded coordinator, one pinned) and 3 pending cards. States: the highlight on a tree row, on a grid card and on a Needs you row; the key list, alone and over a peek; the key list at 820. Also run your browser check script and save its log. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.3 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.3.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 48459de1f6004193d8fb24129ca949ad6b9d75e2 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.3/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.3 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.3/report.md`. Then print KEYS DONE alone on the last line.
