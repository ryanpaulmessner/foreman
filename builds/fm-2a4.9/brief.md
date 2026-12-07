You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/strip-polish, branch fix/session-strips-polish). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix two small bugs in the strips at the top of Sessions.
1. fm-2a4.9: at phone width (390x844) the cards in the "Waiting on you" strip (`#waiting-sessions`) cut their text ("Waiting on you", "name · time"). Apply the same phone rule the Done strip got (see the base: `.bb-session-done-list` and the 600 px media query in `assets/css/app.css`), so each Waiting card shows its full name and text, light and dark. Prefer one shared rule for both strips over a second copy.
2. fm-2a4.10: the Done card's hover title for the finish time is a raw ISO time. Use the shared human time format the board uses for a full time on hover (find the shared helper; do not write a new format). A session name that is cut (1440 and 820) gets its full name as hover title. Give the Waiting cards the same name hover if they cut names the same way.
Change nothing else on the page.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.9.md`, `tickets/fm-2a4.10.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-2a4.8/report.md` (the Done strip phone fix that is in your base, and where it found these two bugs).
- The strip markup and styles: `lib/foreman_web/live/sessions_live.ex` and its components, `assets/css/app.css`; the shared time helpers (how other pages show "2 min ago" with a full time on hover).

## Tickets
fm-2a4.9 and fm-2a4.10 (files tracker). The coordinator claimed them. Do not create or close tickets; report new work in your report.

## Skills
- `tdd`: LiveView tests for the hover titles (the finish time title is the shared human format, not ISO; a card's name element carries the full name as title). None for the layout itself (the proof is the rendered page); keep the strip tests green and assert any new class or element.
- `verify-before-claiming` before writing the report.
- `ux-critique` on your own screenshots at 390 (visual lenses).
- `code-review` on your own diff against 2757b36175d7fa807ed2930d59ac95ed90152f7b before printing the marker: Standards and Spec (fm-2a4.9, fm-2a4.10). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Smallest change that shows the full text. No new copy, no shorter time format, no text hidden behind a tooltip at phone width.
- Desktop (1440) and tablet (820) must look the same as the base, pixel for pixel where you can show it (a title attribute changes no pixel).
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification from a test or a preview: use a logging sender.
- Keep changes to shared files (app.css) small.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L strip-polish-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=strip-polish`, `TMPDIR=/private/tmp/strip-polish/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4842` against a scratch dev database (`foreman_strip_polish_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L strip-polish-scratch`) set as both sockets, stub `claude` and `pi` first on PATH, and a logging macOS sender. The seed approach of the Done strip build is in `/Users/ryanmessner/dev/foreman/builds/fm-2a4.8/report.md`; reuse it. Seed sessions so both strips show: Waiting with one card and with four cards, Done with one and with five; a long session name in each; finish and wait times of "just now", "2 min ago", "3 h ago" and a date. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Prove the hover titles headless (read the title attributes in the rendered page; a tooltip does not show in a screenshot). Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-2a4.9/walkthrough.json` (short: open Sessions, both strips show; the Waiting cards show full text), record it headless against the preview, and leave the preview running for the coordinator with both strips showing. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress <fm-2a4.9 or fm-2a4.10> "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.9 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.9\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.9.md` and `tickets/fm-2a4.10.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at the three widths and both themes, each looked at, with paths in the report.
- Touched suites green; full-suite failures equal the base's (compare against 2757b36175d7fa807ed2930d59ac95ed90152f7b with comm; the known list of main is also in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.9/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.9 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.9/report.md` and the same for fm-2a4.10. Then print STRIP-POLISH DONE alone on the last line.
