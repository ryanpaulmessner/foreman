You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/ui-polish, branch fix/ui-polish). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix three small display bugs. Change nothing else.
1. fm-2a4.11: the Done badge on Sessions (tree and grid rows, and anywhere else the same badge shows) has a text contrast of about 4.3:1. Make it at least 4.5:1 in light and dark, with the smallest colour change, using existing tokens where one fits. No other badge changes.
2. fm-c0i: the shared relative-time component (`TicketDetail.timestamp`, about 43 uses) shows "2 min ago" with a raw ISO string as hover title. Make the hover title the full human time in the board timezone (`ForemanWeb.SnoozeUI.full_time/1` has the format; move it to a fitting time module if that reads better, with unchanged output). The `datetime` attribute stays ISO.
3. fm-w7e.7: the session page line `#session-live-line` says "Live · updated 30 min ago" for a Pi build whose screen changes all the time, because it uses `last_seen_at` only. Use the newest of the last report and the last screen change (the facts the status decision already stores; add no write).

## Read first
- `AGENTS.md`; `tickets/fm-2a4.11.md`, `tickets/fm-c0i.md`, `tickets/fm-w7e.7.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-2a4.9/report.md` (the hover format and the contrast warning, 4.32:1 on the tree Done badges) and `/Users/ryanmessner/dev/foreman/builds/fm-jsa.8/report.md` finding 4 (the Live line).
- The badge styles in `assets/css/app.css` and the session state badge component; `lib/foreman_web/components/ticket_detail.ex` (`timestamp`); `lib/foreman_web/live/session_live.ex` (`#session-live-line`).

## Tickets
fm-2a4.11, fm-c0i and fm-w7e.7 (files tracker). The coordinator claimed them. Do not create or close tickets; report new work in your report.

## Skills
- `tdd`: a test for the timestamp title (full human time, not ISO; `datetime` still ISO); a LiveView test for the Live line with a session that has only screen changes and one that has only reports. None for the colour itself (the proof is the measured contrast).
- `verify-before-claiming` before writing the report.
- `ux-critique` on your own screenshots (visual lenses).
- `code-review` on your own diff against 818ad5ac8d0830e746f7db5b0e259dabcb986063 before printing the marker: Standards and Spec (the three tickets). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Smallest changes. No new copy except the hover title format, which exists already.
- Tests that assert an ISO title on the shared timestamp change to the human format; say how many in the report.
- The badge keeps its hue; change lightness only as far as 4.5:1 needs, in both themes. Report the measured ratio before and after (verify ui prints the contrast warnings).
- Keep changes to shared files (app.css) small.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification from a test or a preview: use a logging sender or `board.os_notifications = false`.
- Do not run `pgrep -fl` or `ps -E` on agent processes. Use `ps -p <pid> -o pid=,lstart=,comm=`.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L ui-polish-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=ui-polish`, `TMPDIR=/private/tmp/ui-polish/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4850` against a scratch dev database (`foreman_ui_polish_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp (`board.os_notifications = false`), a scratch tmux server (`tmux -L ui-polish-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. The seed approach of `/Users/ryanmessner/dev/foreman/builds/fm-2a4.9/report.md` is a good start. Seed: sessions with a Done badge in the tree and the grid; a Waiting card (its time uses the shared timestamp); a Pi build session whose screen changed a few seconds ago and whose last report is 30 min old. Take `verify ui` screenshots (`--viewport <w>x<h> --local-storage phx:theme=<light|dark>`) of Sessions and of that session page at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after; the after runs must have no contrast warning on the Done badge. Look at each image. Prove the hover titles headless (read the title attributes). Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-2a4.11/walkthrough.json` (Sessions with the Done badges; hover a time; the session page Live line), record it headless, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress <ticket> "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.11 --question "<question>" --text $'What: …\nPart of: small follow-ups of the sessions work\nFrom: found while building fm-2a4.11\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in the three tickets has a test or named evidence, cited as file:line in the report.
- Screenshots at the three widths and both themes, each looked at, with paths in the report; the measured badge contrast before and after.
- Touched suites green; full-suite failures equal the base's (compare against 818ad5ac8d0830e746f7db5b0e259dabcb986063 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.11/report.md: what changed, evidence, a `## Try it` block (URLs, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report <ticket> --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.11/report.md` for each of the three tickets. Then print UI-POLISH DONE alone on the last line.
