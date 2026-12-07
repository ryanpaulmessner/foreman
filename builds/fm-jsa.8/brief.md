You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/half-sentence, branch check/half-sentence). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Do fm-jsa.8: the outside check of the epic "safe send", on real sessions. On a separate tmux socket with a scratch board:
1. With a real Claude session and, separately, a real Pi build: type half a sentence into the pane (tmux `send-keys -l` on your scratch server stands in for the hand), press Ask on a card for that session in the scratch board (headless browser), see that the question does not arrive, then type the rest of the sentence and press Enter. Show that the agent got the whole hand-typed sentence unbroken, and that the question arrived one time, after that turn ended, not inside the sentence.
2. With a coordinator and its build: run `foreman send` (this worktree's CLI, against the scratch board) to the build while the build works, and show that the text arrives when the build stops, one time.
This is a check, not a feature: the deliverable is evidence and a report. If a real run shows a bug, fix it in this worktree with a test (smallest fix), run the check again, and report it.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.8.md`, its epic `tickets/fm-jsa.md`, and `tickets/fm-zgd.17.6.md` (the older ticket this check closes); `docs/specs/safe-send.md` (the acceptance line "From outside the code") and `docs/specs/safe-send.design.md`.
- `/Users/ryanmessner/dev/foreman/builds/fm-eww.5/report.md`: how that check ran a scratch board (`FOREMAN_ROLE=all`) with a real Claude and a real Pi on a scratch tmux server, its environment file and the problems it met (Pi session folder variable, workspace trust prompt). Reuse that setup.
- `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md` and `/Users/ryanmessner/dev/foreman/builds/fm-jsa.7/report.md` (Ask from a card and `foreman send`: how the board holds text until the prompt is empty).
- `~/dev/utils/skills/skills/dispatch/scripts/pi-window` (read only): how a Pi build is started with a session id and a pinned model.

## Tickets
fm-jsa.8 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `verify-before-claiming` before writing the report: each acceptance line needs evidence you looked at yourself.
- `tdd` only if you fix a bug: a failing test first at the seam the bug is in.
- `code-review` on your own diff against 2757b36175d7fa807ed2930d59ac95ed90152f7b before printing the marker if you changed code: Standards, Spec (fm-jsa.8) and Risk. Run the axes one after another; spawn no subagents.


## Decisions already made
- The spec and the design pack are approved by Ryan. This ticket proves them; it adds no feature.
- Real agents are allowed here, on your scratch tmux server only (`tmux -L half-sentence-scratch`), in scratch folders under /private/tmp: one real `claude` and one real `pi`. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp. Keep the conversations tiny (two or three short messages each): they cost money.
- Pi model: `anthropic/claude-opus-5-5`, pinned (the ChatGPT model is at its usage limit). Never Sonnet or Haiku.
- Do not run `pgrep -fl` or `ps -E`/`ps e` on agent processes: they print the process environment, which holds secrets. Use `ps -p <pid> -o pid=,lstart=,comm=`.
- The stub `foreman` first on the agents' PATH is for the agents only; your own `foreman send` in run 2 uses this worktree's CLI with `FOREMAN_URL` set to the scratch board.
- The real agents must not reach the live board: in their environment `FOREMAN_URL` points at your scratch board and a stub `foreman` is first on PATH, as in the fm-eww.4 preview.
- If a real `claude` asks for a login or shows a usage limit, stop and ask on a board card (see Build loop); do not try to log in.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification: use a logging sender or switch `board.os_notifications` off in the scratch config.
- Use `psql -X` in scripts.
- If you need a code fix: smallest change, with a test; a migration is reversible and safe while the old code serves pages; stateful behaviour stays on declared `Foreman.Fsm` machines.


## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L half-sentence-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=half-sentence`, `TMPDIR=/private/tmp/half-sentence/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. Start this worktree's server on `PORT=4844` with `FOREMAN_ROLE=all` against a scratch dev database (`foreman_half_sentence_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, and the scratch tmux server `half-sentence-scratch` set as both sockets. Drive the board headless (Playwright or the `walkthrough` skill's record): the card's Ask, the held state the page shows while the half sentence is in the prompt, and the state after delivery. The ticket asks for a video of both runs for each agent: record the headless browser, and beside it save a time-stamped series of pane captures (your scratch server only; one capture every second from before the half sentence to after the question's turn) so the order "half sentence, Ask, rest of sentence, Enter, agent's answer, then the question" can be read from the files. Take `verify ui` screenshots of the held state at 1440x900, 820x1180 and 390x844. Save the exact command lines (they must show the socket name) and the times in `/Users/ryanmessner/dev/foreman/builds/fm-jsa.8/evidence/`. When you are done, stop your server and kill your scratch tmux server; record every PID and its start time; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.8 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.8 --question "<question>" --text $'What: …\nPart of: fm-jsa, safe send\nFrom: found while building fm-jsa.8\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.8.md` has named evidence in the report (file paths, times, the pane text that shows the unbroken sentence and the question after it), for Claude and for Pi, and for `foreman send` to a working build.
- Each run was done at least two times with the same result, or the report says why not.
- The report gives the sentence to use as the close reason of fm-zgd.17.6 (the coordinator closes it).
- If you changed code: touched suites green; full-suite failures equal the base's (compare against 2757b36175d7fa807ed2930d59ac95ed90152f7b with comm; the known list of main is in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.8/report.md: what you ran (commands with the socket), the timeline of each run, the evidence for each acceptance line, any bug found and fixed (with the diff summary and tests) or found and left open, the cost of the real agents if shown, every PID you started and stopped, final gate output if code changed. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.8 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.8/report.md`. Then print HALF-SENTENCE DONE alone on the last line.
