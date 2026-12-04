You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/restart-resume, branch feat/restart-resume). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-eww.4: the restart banner's Resume button resumes the checked sessions. One at a time: the main coordinator first, then other coordinators, then builds. The next one starts when the one before left "starting", failed, or 60 s passed, and not less than 2 s after it. A Pi build resumes on its stored model, pinned. A session that already runs is skipped. Each row shows its result, and a done line shows the counts. A board restart in the middle continues with the rows that are left and starts nothing twice. A second tmux restart closes the batch as interrupted and offers a new one.

## Read first
- `AGENTS.md`; `tickets/fm-eww.4.md` (the full ticket, with the state diagram and the rules to keep) and its epic `tickets/fm-eww.md` (non-goals and ask-first boundaries).
- `docs/specs/session-recovery.md` (decisions 4 and 5; the whole state table) and `docs/specs/session-recovery.design.md`. Mockup links may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- What the ticket before this built (merged; you are on top of it): `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/report.md`, `lib/foreman/tmux_restart.ex`, `lib/foreman/restart_batches.ex`, the batch and row machines (`restart_batch.ex`, `restart_batch_row.ex`, with states and events already declared for this ticket), `lib/foreman/tmux_servers.ex`, `lib/foreman_web/components/restart_banner.ex`, and their tests and `docs/machines/` docs.
- The existing per-session Resume: how a coordinator and a Pi build resume today (the session lifecycle machine, the launcher, the model-resume path that pins the Pi model, "starting" and how a session leaves it), and their tests. This ticket calls that path; it does not change it.

## Tickets
fm-eww.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the batch and row machines (every row of the spec's state table for resuming, done and interrupted; a model-checked or property test for the rules to keep in the ticket: nothing starts before the press, an unchecked row never starts, a row starts at most one time, at most one row is "starting"), the runner with a fake launcher and a fake clock (the order; the next starts on left-starting, failed or 60 s, and not less than 2 s after the one before; a failed coordinator does not stop its builds; already live is skipped), the board restart in the middle (stored state: the rows left resume, a row that was "starting" is not started again), a second tmux restart (interrupted, and a new batch is offered), and LiveView tests for the banner in resuming and done (each row result and its copy, the done line with counts, Dismiss).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 34cc8a5a20434b24152d9e7283a473ebd675aac9 before printing the marker: Standards, Spec (fm-eww.4) and Risk (code that starts agent sessions in tmux, possibly on a paid model; concurrency between the runner, the monitor tick and a board restart; a migration if you add one). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- Nothing starts before Ryan presses Resume. An unchecked session never starts from the banner. A session starts at most one time from one batch; make that hold across a board restart with stored state, not process memory.
- The resume of one session goes through the existing per-session Resume path, unchanged, with the stored model for a Pi build (pinned). This ticket adds no second way to start a session.
- At most one row is "starting" at a time. The 60 s and 2 s times are configured values with a replaceable clock.
- A tmux error never ends a session, never makes a batch and never marks a row as failed by itself: read the spec for what a row shows then.
- If you need a migration, it is reversible and safe to run while the old code serves pages.
- The banner is on the Sessions page only; it must not move the rows when it is absent.
- In tests and the preview, a resume never starts a real `claude` or `pi`: stubs first on PATH, on your own scratch tmux server only.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L restart-resume-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=restart-resume`, `TMPDIR=/private/tmp/restart-resume/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4830` against a scratch dev database (`foreman_restart_resume_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L restart-resume-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed a batch for each new banner state: resuming (rows waiting, one starting, one resumed, one failed, one skipped as already running), done (with the counts), and interrupted with a new batch offered. Show a real run one time: start stub sessions on the scratch tmux server, kill that scratch server, start it again, let the preview find the restart, press Resume, and show the rows resume one at a time in the right order with the stub agents (only your own scratch server). Then restart the preview in the middle of a second run and show that nothing starts twice. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/walkthrough.json`, record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.4 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.4.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 34cc8a5a20434b24152d9e7283a473ebd675aac9 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.4/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.4 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.4/report.md`. Then print RESTART-RESUME DONE alone on the last line.
