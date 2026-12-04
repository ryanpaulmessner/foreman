You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/note-all, branch feat/note-all). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.6: a note to all coordinators waits 10 minutes and lists results. Today the note is typed at once into each free pane, and busy panes are skipped. After this ticket the note becomes one queue message per coordinator and registered session with a 10 min hold; the Sessions page shows a result list after Send, one row per target ("Sent", "Waiting to send (working)", "Not sent: still busy after 10 min", "Not sent: ended"), each with the board's state dot; and `foreman note --all-coordinators` prints the same list as JSON with each target's name and state when the command returns.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.6.md` (the full ticket) and its epic `tickets/fm-jsa.md` (non-goals and ask-first boundaries).
- `docs/specs/safe-send.md` and `docs/specs/safe-send.design.md`. Mockup links may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- Your base is the branch of the ticket before this one (Send message on the session page, not merged yet). Follow its shape and reuse its parts: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/report.md`, `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md`, `lib/foreman/queued_notes.ex` (`enqueue`, kinds, hold times, end states, `run/1`), `lib/foreman/session_messages.ex`, `lib/foreman_web/components/card_question_line.ex`.
- The note today: find the Sessions page form for the note to all coordinators and the CLI command `foreman note --all-coordinators` (its `delivered` and `skipped` output), with their tests. `lib/foreman/pane_typer.ex` is the one function that types.

## Tickets
fm-jsa.6 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the queue (a note row for a busy coordinator is typed one time when it becomes idle inside 10 min; after 10 min it ends as expired and nothing is typed later; an ended target ends as "ended"), a LiveView test of the result list with one row per state, and a CLI test of the JSON output (every target with its state).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against a72a5c31b1b321d01095b6e0f808910994c73ec0 before printing the marker: Standards, Spec (fm-jsa.6) and Risk (the board types into agent panes; a CLI output shape that agents read changes). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- All typing goes through the message queue and `Foreman.PaneTyper`; this ticket adds no new way to type. A message is typed at most one time.
- The hold time is 10 minutes (Ryan chose "Wait 10 min" on card b49fe4e7). The clock for it must be replaceable in tests.
- The result list uses the board's own state dot and the shared time format. Same words for the same state as the spec's table.
- The CLI JSON keeps the keys that callers read today if you can (`delivered`, `skipped`); if the new list must replace them, say so in the report with the old and the new shape, and change the CLI's own help text. Do not edit skills in ~/dev/utils/skills: report the text that must change there.
- A coordinator that sends the note is not a target of its own note, as today.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L note-all-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=note-all`, `TMPDIR=/private/tmp/note-all/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4828` against a scratch dev database (`foreman_note_all_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L note-all-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed coordinators for each row of the result list: sent (idle), waiting (working), not sent after 10 min (use a short configured hold or an old row), not sent ended. Send one note from the page through the real queue into a real idle scratch pane (a stub agent pane is enough when the prompt reader can read it; else say so). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-jsa.6/walkthrough.json`, record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.6 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.6 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.6\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.6.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against a72a5c31b1b321d01095b6e0f808910994c73ec0 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.6/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.6 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.6/report.md`. Then print NOTE-ALL DONE alone on the last line.
