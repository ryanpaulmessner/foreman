You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/draft-line, branch fix/waiting-draft-line). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.10. When a queued message (Ask from a card, a card question, `foreman send`, a note) is held because the target session has text in its prompt, the board shows "Waiting to send: <session> is working." although the session is idle. Ryan decided on a card (2026-12-07, request b487ab6f): add a line for the draft case. The line is exactly: "Waiting to send: <session> has text in its prompt." The working line stays for a session that works. Show the right line everywhere the waiting line shows today (the card, the session page, any other place; find them all), and give the CLI the same reason where it prints the held state, if it prints one today. Change nothing else.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.10.md` and its epic `tickets/fm-jsa.md`; `docs/specs/safe-send.md` (decision 2, the prompt check, and the UI states table) and `docs/specs/safe-send.design.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-jsa.8/report.md` (finding 2: how the line was seen on real sessions, and the scratch setup with real agents) and `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md` (the build that added the waiting line).
- The queue (`lib/foreman/queued_notes.ex` and its machine), where the hold reason is decided (session works, or the prompt is not empty), and where the waiting line is rendered.

## Tickets
fm-jsa.10 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: a held message with a working target gives the working line; a held message with an idle target that has text in its prompt gives the draft line; when the reason changes while the message waits (the draft is sent and the session starts to work) the line follows; LiveView tests for the card and the session page with both lines.
- `verify-before-claiming` before writing the report.
- `ux-critique` on your own screenshots (visual lenses).
- `code-review` on your own diff against b6d0fc9ca92576f96b789ef91b9beff1ed319540 before printing the marker: Standards, Spec (fm-jsa.10) and Risk if you store a new fact or change the queue machine. Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The copy is decided: "Waiting to send: <session> has text in its prompt." Do not write other new copy.
- Prefer to derive the reason from facts the queue already has at each check. If you must store the reason, put it on the declared `Foreman.Fsm` machine or its row facts, never an ad hoc status field; a migration is reversible and safe while the old code serves pages; regenerate the machine doc in `docs/machines/` if the machine changes.
- Do not edit `docs/specs/*`; put the spec line that must change in your report, the coordinator edits the spec.
- When the reason is not known (old rows), show the working line as today.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification from a test or a preview: use a logging sender.
- No real agents in this build: stub `claude` and `pi` on a scratch tmux server are enough (a stub that shows a prompt with text in it).
- Do not run `pgrep -fl` or `ps -E` on agent processes. Use `ps -p <pid> -o pid=,lstart=,comm=`.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Add no second write to the session row in the status tick.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L draft-line-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=draft-line`, `TMPDIR=/private/tmp/draft-line/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4846` against a scratch dev database (`foreman_draft_line_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp (`board.os_notifications = false`), a scratch tmux server (`tmux -L draft-line-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. The setup of `/Users/ryanmessner/dev/foreman/builds/fm-jsa.8/report.md` (scratch repo with one ticket, cards asked with this worktree's CLI against the scratch board) is a good start. Seed two held messages that stay held: one for a session that works (working line) and one for an idle session with text in its prompt (draft line), each on a pending card. Take `verify ui` screenshots (`--viewport <w>x<h> --local-storage phx:theme=<light|dark>`) of the card and of the session page at 1440x900, 820x1180 and 390x844, light and dark. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/walkthrough.json` (open the card with the draft line, then the card with the working line), record it headless, and leave the preview running for the coordinator with both cards held. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.10 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.10 --question "<question>" --text $'What: …\nPart of: fm-jsa, safe send\nFrom: found while building fm-jsa.10\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.10.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of both lines on the card and on the session page at the three widths and both themes, each looked at, with paths in the report.
- Touched suites green; full-suite failures equal the base's (compare against b6d0fc9ca92576f96b789ef91b9beff1ed319540 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.10/report.md: what changed, evidence, a `## Try it` block (URL of each card and of the session page, PIDs with start times, database, seed command, walkthrough path, record result, video path), the spec line to change, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.10 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.10/report.md`. Then print DRAFT-LINE DONE alone on the last line.
