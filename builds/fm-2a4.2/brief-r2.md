You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/card-snooze, branch feat/card-snooze). A coordinator session (foreman) dispatched you and will read your output. This is round 2 of ticket fm-2a4.2: a first builder implemented the feature, reached its context limit, and left an exact list of what remains. Its work is on this branch as a WIP commit. You finish the ticket. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Finish fm-2a4.2: Ryan can snooze a pending card in Needs you for 1 hour, until tonight (19:00) or until tomorrow (09:00); a snoozed card leaves the list, the counts, the drawer, the notifications and the Sessions strip, and comes back at its time, on Wake, or early when the agent replies or updates the card. Round 1 built the table, the machine, the readers, the wake paths, the notifications and the Needs you screen, with 24 screenshots. What remains is in the section "Exactly what remains" of `/Users/ryanmessner/dev/foreman/builds/fm-2a4.2/report.md`: two edge-case bugs it found in its own work (a stale result timer; a snooze from another tab shown as "closed elsewhere"), the missing acceptance tests, the three review axes on the whole diff, the 390-wide check, and the final gate. Do every item on that list.

## Read first
- First: `/Users/ryanmessner/dev/foreman/builds/fm-2a4.2/report.md` (round 1's checkpoint: what changed, evidence, and the numbered list "Exactly what remains"), then `git show --stat HEAD` and the diff of the WIP commit.
- `AGENTS.md`; `tickets/fm-2a4.2.md` (the full ticket: what to build, data, acceptance) and its epic `tickets/fm-2a4.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-polish.md` and `docs/specs/sessions-polish.design.md` (the UI states table and the open review findings), and the mockup the ticket links.
- `lib/foreman/requests.ex` (the pending query near `pending`, and every caller of it), `lib/foreman/request.ex`, `lib/foreman/card_list.ex`, `lib/foreman/card_panel.ex`, `lib/foreman/request_drawer.ex`, `lib/foreman/os_notifications.ex` and `os_notification.ex`, `lib/foreman/waiting_without_card.ex`, `lib/foreman/card_messages.ex` (card reply) and the `ask update` path, the Needs you LiveView and the nav count under `lib/foreman_web/`, the board's 3 s tick, and their tests.

## Tickets
fm-2a4.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the snooze machine (declared with `Foreman.Fsm`; one test per row of the spec's state table, with a fake clock), the two forms of the pending-cards query and every reader's choice between them, the wake paths (time, Wake, Undo, card reply, ask update, card closed, board start), the notification with a fake sender (one per wake, none after a reload), and LiveView tests for each Needs you state in the ticket.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against a4fc36103a0aa81238db73711cf15b7d90c53399 before printing the marker (the whole diff from the base, round 1 and yours): Standards, Spec (fm-2a4.2) and Risk (a migration on a shared table). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Round 1's design stands (one `snoozes` table for cards and sessions, `Requests.pending_visible/0` for the readers that leave snoozed cards out, claims that survive a restart). Change it only where a review finding requires it, and say why.
- On item 5 of the list (a crash between the claim and the native notification can lose that one notification): this fail-closed rule is accepted, the same as the browser ledger; state it in the report and do not build a retry.
- The mockup artifact is not reachable for you; the spec's UI states table and the design pack's findings are the reference.
- The WIP commit is the coordinator's. Do not commit.
- Build the snooze table and machine for both subject types (card and session); this ticket uses the card type only. A later ticket adds session snooze on the same table.
- Readers that leave snoozed cards out: the Needs you list, the inbox number (nav and page title), the request drawer, the notifications, the "Waiting on you" strip on Sessions. All other readers keep the full list and show "snoozed until <time>"; the waiting-without-card check still counts a snoozed card as a card.
- `foreman wait` on a snoozed card stays pending and gets the answer as today. No change to what the agent sees (an ask-first boundary).
- Times are in the board's time zone setting; a choice less than 15 minutes away is not offered; each choice shows its clock time.
- On board start, load the open snoozes and wake each one whose time has passed, with one notification each.
- Copy is in the ticket and the spec's UI states table; use it exactly.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L card-snooze-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=card-snooze`, `TMPDIR=/private/tmp/card-snooze/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; the test database exists from round 1; run `MIX_ENV=test mix ecto.migrate`. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Round 1 saved the base failure list in its evidence folder (`evidence/backend-handoff/` and `evidence/ui-checkpoint/`); compare yours with `comm`. Use `psql -X` in scripts. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4814` against a scratch dev database (`foreman_card_snooze_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L card-snooze-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed about 6 pending cards of several kinds. States: an open card with the Snooze menu open, the "Snoozed until <time>." line with Undo, the folded and the open "Snoozed <n>" group with Wake, the empty list with some snoozed ("Nothing needs you now. <n> snoozed."), a ticket page that shows the card as pending with "snoozed until <time>", and the error line "Not snoozed. Try again." Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900 and 820x1180, light and dark, before your change and after it. Look at each image: compare it with the mockup, and check that row heights do not change on hover. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.2 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.2.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against a4fc36103a0aa81238db73711cf15b7d90c53399 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.2/report-r2.md: what changed in round 2, the whole ticket's acceptance evidence (round 1 and 2), evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.2 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.2/report-r2.md`. Then print CARD-SNOOZE DONE alone on the last line.
