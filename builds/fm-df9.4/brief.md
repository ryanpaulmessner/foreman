You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/picker, branch feat/picker). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-df9.4: the go-to picker. `/`, Cmd+K or Ctrl+K opens an overlay in the middle of the page with one text box and a list of live sessions, pending cards and pages. Typing filters the list and marks the matched letters; `w`, `k` or `i` then Space sets a status filter shown as a chip; Enter opens the row; Shift+Enter (or the row's Peek button) opens a session's peek; Esc closes the picker and leaves what was open before it. The peek panel, the keyboard keys, the key list and the panel machine are on this branch from the tickets before this one.

## Read first
- `AGENTS.md`; `tickets/fm-df9.4.md` (the full ticket) and its epic `tickets/fm-df9.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-navigation.md` (decision 3 and the panel state table) and `docs/specs/sessions-navigation.design.md`. Mockup links in the ticket may not be reachable for you; then the spec's UI states table and the design pack are the reference. Do not edit files under `docs/specs/`.
- On this branch: `lib/foreman/keys.ex` (the key table and the `g` prefix machine), `lib/foreman_web/keys.ex`, `assets/js/keys.js`, `lib/foreman/panels.ex` and `docs/machines/panels.md` (page only, peek open, key list open, key list over peek), `lib/foreman_web/panels.ex` (the Keys dialog; the picker belongs beside it), `assets/js/panels.js` (Esc, the focus stack), `lib/foreman_web/live/peek_live.ex`, `lib/foreman_web/session_state.ex` (the shared badge and status line), and the reports `/Users/ryanmessner/dev/foreman/builds/fm-df9.4/report.md` and `/Users/ryanmessner/dev/foreman/builds/fm-df9.2/report-r2.md`.
- The Sessions LiveView (how live sessions are listed and ordered), `Foreman.Requests.pending_visible/0` (the card order), the nav in the layouts (the page list), and their tests. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## Tickets
fm-df9.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the key table (the picker keys `/`, Cmd+K and Ctrl+K are in the table and in the ? list; the existing table test must still fail on a drift), the panel machine (picker open, picker open over the peek, and each step of the spec's state table for them), the match and ranking function as a pure Elixir function (name, ticket, branch, coordinator, card question, page name; matched letters; three letters of a session name leave that session on top), LiveView tests for the list (order: Waiting on you, Working, Idle, then cards, then pages; kept current while open; each UI state and its copy; the status chip on and off; Enter, Shift+Enter and the row's Peek button), and a browser check script for what LiveView tests cannot prove (the keyboard types into the picker's box while it is on top; `j n g ?` typed there are letters; `w` then Space makes a chip and Backspace on the empty box removes it; Up, Down, Ctrl+N, Ctrl+P; Esc with the picker over a peek closes only the picker; focus stays inside and goes back where it was; Cmd+K or Ctrl+K from inside a text box opens the picker only if the spec allows it, else it does nothing: read the spec and say which in the report).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against c2a6d037565969cd177c2fdf115f4bdcd340075d before printing the marker: Standards, Spec (fm-df9.4) and Risk (it changes code that every page loads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop). Cmd+K / Ctrl+K is the one allowed chord.
- The picker is one more panel of the existing panel component and machine; a page does not need to know about it. While it is on top, the other keys do not act.
- The list is read when the picker opens and kept current while it is open (the board's existing pubsub topics; no polling faster than the pages use today).
- The Done group and the `d` chip are a later ticket: leave room, do not build them.
- Typing into a session, or any action other than go-to and peek, is out of scope.
- Enter and Space on a focused button or link keep the control's own action (the rule of the keys ticket); the row's Peek button in the picker must work with the keyboard and the mouse.
- A chip that is on needs a clear "on" style. Each icon button needs a tooltip and an accessible name.
- Use `psql -X` in scripts.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L picker-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=picker`, `TMPDIR=/private/tmp/picker/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4825` against a scratch dev database (`foreman_picker_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L picker-scratch`) set as both sockets, `PREVIEW=1`, and stub `claude` and `pi` first on PATH. Seed about 12 sessions (coordinators with builds; Waiting on you, Working and Idle; names that share letters, for example release-build, release-docs, review-output) and 3 pending cards. States: the picker with an empty box, with results (matched letters marked), with no results, with a status chip on, with no results and a chip (the remove button), and with no sessions and no cards (pages only); the picker over a peek. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Also run your browser check script and save its log. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-df9.4/walkthrough.json` (the recorder can click and fill but cannot press keys: use the box and the buttons, and tell Ryan the keys in the step text), record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.4 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.4.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against c2a6d037565969cd177c2fdf115f4bdcd340075d with comm).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.4/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.4 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.4/report.md`. Then print PICKER DONE alone on the last line.
