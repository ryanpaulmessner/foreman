You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/done-strip, branch fix/done-strip-phone). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix fm-2a4.8: at phone width (390x844) a card in the Done strip on Sessions cuts its finish time ("finished 2…"). It must show the full text ("finished 2 min ago"), by a wrap or a second line, in light and dark. Look at the whole Done strip card at 390 while you are there (long session names, long project and ticket text, one card and five cards) and fix any other cut or overlap you find in it. Change nothing else on the page.


## Read first
- `AGENTS.md`; `tickets/fm-2a4.8.md`; the image `/Users/ryanmessner/dev/foreman/builds/fm-jsa.6/evidence/r2-done-390x844-review.png` (the bug).
- The Done strip markup and styles in the Sessions page (`lib/foreman_web/live/sessions_live.ex` and its components, `assets/css/app.css`), and `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md` (the build that added the strip).
- Your base holds the full "sessions attention" stack (snooze, finish notification), not all merged yet.


## Tickets
fm-2a4.8 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.


## Skills
- `tdd`: none for the layout itself (a CSS change; the proof is the rendered page). If you change markup, keep the LiveView tests of the Done strip green and add an assertion for any new element.
- `verify-before-claiming` before writing the report.
- `ux-critique` on your own screenshots at 390 (visual lenses).
- `code-review` on your own diff against 54c69ffef6d52b30321f33358bfa40edd43aef89 before printing the marker: Standards and Spec (fm-2a4.8). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.


## Decisions already made
- Smallest change that shows the full text. No new copy, no shorter time format, no hidden text behind a tooltip.
- Desktop (1440) and tablet (820) must look the same as the base, pixel for pixel where you can show it.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification from a test or a preview: use a logging sender.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (app.css) small.
- Use `psql -X` in scripts.


## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L done-strip-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=done-strip`, `TMPDIR=/private/tmp/done-strip/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4836` against a scratch dev database (`foreman_done_strip_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L done-strip-scratch`) set as both sockets, stub `claude` and `pi` first on PATH, and a logging macOS sender. Seed sessions so the Done strip shows: one card; five cards; a long session name; a long project and ticket text; finish times of "just now", "2 min ago", "3 h ago" and a date. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-2a4.8/walkthrough.json` (a short one: open Sessions at phone width, the Done strip shows the full finish time), record it headless against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.


## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.8 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.8 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.8\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.8.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 54c69ffef6d52b30321f33358bfa40edd43aef89 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.8/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.8 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.8/report.md`. Then print DONE-STRIP DONE alone on the last line.
