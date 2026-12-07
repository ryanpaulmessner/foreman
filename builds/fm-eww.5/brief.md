You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/real-restart, branch check/real-restart). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Do fm-eww.5: the outside check of the epic "session recovery". On a separate tmux socket with a scratch board, start one real Claude coordinator and one real Pi build, give each a short conversation with a fact to remember (for example a code word), run `tmux kill-server` on that socket only, and show that: the banner lists the sessions within two board ticks; Resume brings both back; each agent continues its conversation (it answers with the code word it was given before the restart); each ended session page showed a screen at most 60 s older than the restart. This is a check, not a feature: the deliverable is evidence and a report. If the real run shows a bug, fix it in this worktree with a test (smallest fix), run the check again, and report it.


## Read first
- `AGENTS.md`; `tickets/fm-eww.5.md` and its epic `tickets/fm-eww.md`; `docs/specs/session-recovery.md` (acceptance line "From outside the code") and `docs/specs/session-recovery.design.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/report.md`, section "Try it": how that build ran a board with `FOREMAN_ROLE=all` against a scratch socket with stub agents, its environment file and seed. Reuse that setup with real agents. Also its "Other open items": the single Resume can refuse with "Its old pane is still open".
- `/Users/ryanmessner/dev/foreman/builds/fm-eww.2/report.md` and `fm-eww.3/report.md` (snapshots of the last screen, the banner).
- `~/dev/utils/skills/skills/dispatch/scripts/pi-window` (read only): how a Pi build is started with a session id and a pinned model, so your real Pi session is registered the way a real build is.


## Tickets
fm-eww.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.


## Skills
- `verify-before-claiming` before writing the report: each acceptance line needs evidence you looked at yourself.
- `tdd` only if you fix a bug: a failing test first at the seam the bug is in.
- `code-review` on your own diff against 775d035407b215bd68b7ca26d49a001d04f5f545 before printing the marker if you changed code: Standards, Spec (fm-eww.5) and Risk. Run the axes one after another; spawn no subagents.


## Decisions already made
- The spec and the design pack are approved by Ryan. This ticket proves them; it adds no feature.
- Real agents are allowed here, on your scratch tmux server only (`tmux -L real-restart-scratch`), in scratch folders under /private/tmp: one real `claude` and one real `pi`. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp. Keep the conversations tiny (two or three short messages each): they cost money.
- Pi model: `anthropic/claude-opus-5-5`, pinned (the ChatGPT model is at its usage limit). Never Sonnet or Haiku.
- The real agents must not reach the live board: in their environment `FOREMAN_URL` points at your scratch board and a stub `foreman` is first on PATH, as in the fm-eww.4 preview.
- If a real `claude` asks for a login or shows a usage limit, stop and ask on a board card (see Build loop); do not try to log in.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification: use a logging sender or switch `board.os_notifications` off in the scratch config.
- Use `psql -X` in scripts.
- If you need a code fix: smallest change, with a test; a migration is reversible and safe while the old code serves pages; stateful behaviour stays on declared `Foreman.Fsm` machines.


## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L real-restart-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=real-restart`, `TMPDIR=/private/tmp/real-restart/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. Start this worktree's server on `PORT=4838` with `FOREMAN_ROLE=all` against a scratch dev database (`foreman_real_restart_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, and the scratch tmux server `real-restart-scratch` set as both sockets. Drive the banner headless (Playwright or the `walkthrough` skill's record): the banner after the kill, Resume, the rows going to Resumed, then each session page. Record a short headless video of that run and take `verify ui` screenshots of the banner and of each ended session page (with its last screen and the age of that screen) at 1440x900, 820x1180 and 390x844. Save the exact command lines (they must show the socket name), the tmux pane captures before the kill and after the resume (your scratch server only), and the times (last snapshot, kill, banner shown, resumed) in `/Users/ryanmessner/dev/foreman/builds/fm-eww.5/evidence/`. When you are done, stop your server and kill your scratch tmux server; record every PID and its start time; stop nothing but your own PIDs, by PID.


## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.5 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.5.md` has named evidence in the report (file paths, times, the pane text that shows each agent continued its conversation).
- The run was done at least two times with the same result, or the report says why not.
- If you changed code: touched suites green; `mix precommit` failures equal the base's (compare against 775d035407b215bd68b7ca26d49a001d04f5f545 with comm; the known list of main is in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.


## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.5/report.md: what you ran (commands with the socket), the timeline, the evidence for each acceptance line, any bug found and fixed (with the diff summary and tests) or found and left open, the cost of the real agents if shown, every PID you started and stopped, final gate output if code changed. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.5 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.5/report.md`. Then print REAL-RESTART DONE alone on the last line.

