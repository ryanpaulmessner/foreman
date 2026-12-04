You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/session-snooze, branch feat/session-snooze). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-2a4.5: snooze a session until a set time. A Snooze action (1 hour, Tonight, Tomorrow, as on a card) on a session row that is Working, Done or Idle, in the Tree and Grid views. A snoozed session shows only in a folded "Snoozed <n>" group under the tree (name, "until <time>", Wake), shows no Done mark, and is not counted in "Done <m>". It wakes at its time, by Wake, or early when it starts to wait on Ryan. A session that finished while snoozed is Done when it wakes. A session that ends closes its snooze. A session that waits on Ryan has no session Snooze action.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.5.md` (the full ticket, with the state diagram and the rule to keep) and its epic `tickets/fm-2a4.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-polish.md` (decision 6, the UI states table) and `docs/specs/sessions-polish.design.md` (the open review findings: the row actions go at the right end of the row beside Focus terminal, not under the badge). Mockup links may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- The card snooze, which this ticket reuses: `/Users/ryanmessner/dev/foreman/builds/fm-2a4.2/report.md` and `report-r2.md` (the snooze table and machine with a subject type, the times 1 hour / Tonight / Tomorrow, the wake job, the menu component and its copy), and its code and tests.
- Done and seen, merged: `/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md`, `lib/foreman_web/session_state.ex` (the label rule and the counts), `lib/foreman_web/live/sessions_live.ex`, `lib/foreman_web/session_grid.ex`, `lib/foreman_web/components/session_actions.ex` (the row actions), the "Waiting on you" and "Done" strip, and the picker (`lib/foreman/picker.ex`), which lists sessions too.

## Tickets
fm-2a4.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the snooze machine with the session subject (snooze from Working, Done and Idle; refused for a session that waits on Ryan; wake at the time with a fake clock; Wake; early wake when the session starts to wait on Ryan by a card, a permission prompt or a usage limit; a session that ends closes its snooze; a board restart keeps the snoozes and wakes the ones whose time passed), the label rule and the counts (a snoozed session has no Done mark and is not in "Done <m>"; one that finished while snoozed is Done when it wakes), and LiveView tests for Tree and Grid (the action and its menu, the folded "Snoozed <n>" group with name, "until <time>" and Wake, a failed snooze shows "Not snoozed. Try again.").
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 34cc8a5a20434b24152d9e7283a473ebd675aac9 before printing the marker: Standards, Spec (fm-2a4.5) and Risk (it hides sessions from the page Ryan uses to find work that waits; it changes code that every session row uses; a migration if you add one). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- Rule to keep, above all others: a session that waits on Ryan is never hidden by a session snooze. The early wake happens in the same step that moves the session to waiting, not on a later tick.
- Reuse the snooze table, machine, times, wake job and menu of the card snooze with the session subject type. Do not make a second snooze system. The card snooze must behave as before.
- The row action goes at the right end of the row beside the pin, the seen mark and Focus terminal: an icon button with a tooltip and an accessible name; the row height stays the same.
- The "Snoozed <n>" group is folded by default and is absent when nothing is snoozed; it must not move the rows when absent.
- A snoozed session stays in the picker and in the keys' row order as the spec says; if the spec does not say, leave them as they are and name it in the report.
- If you need a migration, it is reversible and safe to run while the old code serves pages.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Add no second write to the session row in the status tick.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L session-snooze-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=session-snooze`, `TMPDIR=/private/tmp/session-snooze/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4832` against a scratch dev database (`foreman_session_snooze_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L session-snooze-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 12 sessions: coordinators with builds; Working, Done, Idle and Waiting on you; three snoozed (one that was Working, one Done, one Idle, with different times). States: the Snooze menu open on a row, the folded and the open "Snoozed <n>" group, the page with nothing snoozed, Tree and Grid, and the "Not snoozed. Try again." message. Show one wake by Wake and one early wake (a snoozed session that starts to wait on Ryan comes back at once). Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-2a4.5/walkthrough.json`, record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.5 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.5.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 34cc8a5a20434b24152d9e7283a473ebd675aac9 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.5/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.5 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.5/report.md`. Then print SESSION-SNOOZE DONE alone on the last line.
