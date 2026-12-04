You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/restart-banner, branch feat/restart-banner). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-eww.3: the board detects a tmux restart and shows the banner. The board remembers each tmux server's start time. A new server, or no server with two or more sessions ending together, gives those sessions the end reason "restart" and makes one stored batch. The Sessions page shows a banner with the list of those sessions, default checks, and Dismiss. The batch closes after 24 h. The Resume button is there but off: resuming is the next ticket.

## Read first
- `AGENTS.md`; `tickets/fm-eww.3.md` (the full ticket, with the data and state diagrams) and its epic `tickets/fm-eww.md` (non-goals and ask-first boundaries).
- `docs/specs/session-recovery.md` (decisions 2 and 3; the offered, dismissed and expired rows of the state table) and `docs/specs/session-recovery.design.md`. Mockup links may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- What the tickets before this built: `/Users/ryanmessner/dev/foreman/builds/fm-eww.1/report.md` (end reason and `ended_from` on a session row) and `/Users/ryanmessner/dev/foreman/builds/fm-eww.2/report.md` (the saved last screen).
- The code that ends sessions today: the session monitor and its tick (`lib/foreman/session_status_monitor.ex`, `lib/foreman/session_status_observer.ex`), `lib/foreman/agent_sessions.ex` (end, end reason), `lib/foreman/session_targets.ex` (tmux listing; where a server start time can be read), the session lifecycle machine and `docs/machines/`, the Sessions LiveView, the existing per-session Resume and its "cannot resume" reason text, and their tests.

## Tickets
fm-eww.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the detection with a fake tmux runner (every acceptance line of the ticket: new start time; no server with two or more live sessions; no server with one; a tmux error ends nothing), the batch as a declared `Foreman.Fsm` machine (offered, dismissed, expired here; the other states and events declared as the design pack names them so the next ticket fills them in, without dead code paths that run), the stored batch and rows (a board restart shows the same banner with the same checks; at most one batch open; a second restart adds to the open batch), the 24 h close with a fake clock, and LiveView tests for the banner (rows, default checks, the no-checkbox row with its reason, Dismiss, Resume off).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against fe9f730a98da8c381bd48d9b26229e1366425569 before printing the marker: Standards, Spec (fm-eww.3) and Risk (a migration, and code that ends sessions). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- Nothing is started or resumed by this ticket. The Resume button is rendered off with a short reason; no code path starts a session from the banner.
- A tmux error or an unreadable listing never ends a session and never makes a batch. Only a confirmed new server start time, or a confirmed missing server with two or more live sessions, does.
- The detection runs inside the monitor's existing tick and adds at most one tmux command per socket per tick; say the count in the report (the monitor's command-count tests show today's numbers).
- The migration is reversible and safe to run while the old code serves pages.
- Default checks: not checked for a session idle for more than 24 h or on a paid model (read the spec for how "paid model" is known); no checkbox, with the board's existing reason text, for a session that cannot resume.
- The banner is on the Sessions page only, above the lists; it must not move the rows when it is absent.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L restart-banner-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=restart-banner`, `TMPDIR=/private/tmp/restart-banner/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4827` against a scratch dev database (`foreman_restart_banner_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L restart-banner-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed a batch for each banner state: offered with a mix of rows (checked, not checked for idle over 24 h, not checked for a paid model, no checkbox with a reason), nothing can resume, nothing checked, and no batch. Show a real detection one time: start sessions on the scratch tmux server, kill that scratch server, start it again, and let the preview's monitor find the restart (only your own scratch server). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-eww.3/walkthrough.json`, record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-eww.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-eww.3 --question "<question>" --text $'What: …\nPart of: fm-eww, recovery after a restart\nFrom: found while building fm-eww.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-eww.3.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against fe9f730a98da8c381bd48d9b26229e1366425569 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-eww.3/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-eww.3 --path /Users/ryanmessner/dev/foreman/builds/fm-eww.3/report.md`. Then print RESTART-BANNER DONE alone on the last line.
