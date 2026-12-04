You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/picker-done, branch feat/picker-done). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-df9.5: the parts of the navigation spec that need the Done state. (1) `n`: after the last pending card it goes to the Done sessions, one by one, on the Sessions page with the peek open, then to the first card again. (2) The picker gets a Done group between Waiting on you and Working, and the `d` then Space chip. (3) A peek shown for 2 s in a focused, visible browser tab counts as seeing the session, so its Done mark clears.

## Read first
- `AGENTS.md`; `tickets/fm-df9.5.md` (the full ticket) and its epic `tickets/fm-df9.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-navigation.md` and `docs/specs/sessions-navigation.design.md`; `docs/specs/sessions-polish.md` (the Done state and the seen rule). Mockup links in the ticket may not be reachable for you; then the specs' UI states tables and the design packs are the reference. Do not edit files under `docs/specs/`.
- What is merged and you build on: the picker (`/Users/ryanmessner/dev/foreman/builds/fm-df9.4/report.md`, `lib/foreman/picker.ex` with `statuses/0` and `arrange/1`, `lib/foreman_web/live/picker_live.ex`, `assets/js/picker.js`), the keys (`lib/foreman/keys.ex`, `lib/foreman_web/keys.ex`, `assets/js/keys.js`, the `n` key), the peek (`lib/foreman_web/live/peek_live.ex`, `assets/js/panels.js`), and Done with the seen rule (`/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md` and the fm-2a4.3 files in that folder or `builds/fm-2a4.3/`: how the session page marks a session seen after 2 s in a focused, visible tab; `lib/foreman_web/session_state.ex`).
- The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## Tickets
fm-df9.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the `n` order as a pure function (no cards and one Done session; one card and one Done session gives card, session, card; several of each; wraps), the picker (`arrange/1` puts Done between Waiting on you and Working; `statuses/0` has `d`; the chip filters to Done only), the key table and the `?` list show the `d` filter (the existing drift test must still fail on a drift), LiveView tests (the `n` target opens the peek on the Sessions page; a seen event from the peek clears Done; no seen event leaves it), and a browser check script for what LiveView tests cannot prove (a peek shown 2 s in a focused tab clears Done; a peek closed before 2 s does not; a background or hidden tab does not; `d` then Space in the picker).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 34cc8a5a20434b24152d9e7283a473ebd675aac9 before printing the marker: Standards, Spec (fm-df9.5) and Risk (it changes code that every page loads, and it writes the seen time of a session). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop). Cmd+K / Ctrl+K is the one allowed chord.
- The seen rule is the one already built for the session page: reuse its hook and its server function for the peek; do not write a second rule. 2 s, focused and visible, the same values.
- The `d` chip and the Done group each add one entry to the lists the picker already reads (`statuses/0`, the group order); a Done session leaves the Idle group.
- `n` uses the same order for cards as Needs you; the Done sessions come after the last card, in the Sessions page order.
- Typing into a session, or any action other than go-to and peek, is out of scope.
- Use `psql -X` in scripts.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L picker-done-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=picker`, `TMPDIR=/private/tmp/picker/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4831` against a scratch dev database (`foreman_picker_done_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L picker-done-scratch`) set as both sockets, `PREVIEW=1`, and stub `claude` and `pi` first on PATH. Seed about 10 sessions (Waiting on you, Working, Idle and three Done) and 2 pending cards. States: the picker with an empty box (the Done group in its place), with the `d` chip on, with the `d` chip and no Done session; the `?` list; the peek of a Done session before and after the 2 s (the mark clears on the row behind it); `n` at the last card going to a Done session. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Also run your browser check script and save its log. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-df9.5/walkthrough.json` (the recorder can click and fill but cannot press keys: use the box and the buttons, and tell Ryan the keys in the step text), record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.5 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.5.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 34cc8a5a20434b24152d9e7283a473ebd675aac9 with comm).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.5/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.5 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.5/report.md`. Then print PICKER-DONE DONE alone on the last line.
