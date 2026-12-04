You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/finish-notify, branch feat/finish-notify). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-2a4.6: notify Ryan when a coordinator finishes its turn. When a session becomes Done and is still Done 5 s later, the board sends one notification: title "<session> finished", body "<project> · <ticket or kind>". It is sent for coordinators, and for a build only when its coordinator is not live. It goes out on the same two channels as card notifications, through a new session path beside the card path: the macOS notification (no click action) and the browser notification, where a click opens the session page. One notification per finish (key: the session and its finish time). `board.finish_notifications = false` turns it off. A snoozed session sends none until it wakes; if it is Done when it wakes, it is sent then. Card notifications do not change.

## Read first
- `AGENTS.md`; `tickets/fm-2a4.6.md` (the full ticket, with the flow) and its epic `tickets/fm-2a4.md` (non-goals and ask-first boundaries).
- `docs/specs/sessions-polish.md` (decision 8, and decision 6 for the snooze rule) and `docs/specs/sessions-polish.design.md`. Mockup links may not be reachable for you.
- Your base holds every earlier ticket of the epic, not all merged yet: Done and seen (`/Users/ryanmessner/dev/foreman/builds/fm-2a4.4/report.md`), session snooze (`/Users/ryanmessner/dev/foreman/builds/fm-2a4.5/report.md`: `label_facts(row).session_snoozed_until`, `Foreman.Snoozes.session_until/1`, the wake paths).
- The card notifications today: the macOS sender and the browser notification path (the OS notification module and its tests, `test/scripts/browser_notifications_test.mjs`, the page script that shows a browser notification and its click), how a card notification is sent one time, and the board config schema and its check (`board.*` keys).
- `lib/foreman_web/session_state.ex` (the label rule: when a session is Done), the session monitor and `agent_sessions.ex` (`observe_status`, where `finished_at` is set).

## Tickets
fm-2a4.6 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams, with a fake sender and a fake clock: a coordinator that becomes Done sends one notification on each channel after 5 s; seen within the 5 s sends none; a build with a live coordinator sends none and a build whose coordinator ended sends one; a snoozed session sends none, and one when it wakes Done; a reload and a board restart send none again for the same finish (stored key: session and finish time); `board.finish_notifications = false` sends none and the config check accepts the key; the browser notification's click opens the session page (the existing script test pattern); the card notification tests pass unchanged.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 95b1f58e65f3b2994348cb4ebeb593d64b4e63a7 before printing the marker: Standards, Spec (fm-2a4.6) and Risk (it interrupts Ryan: a wrong or repeated notification is the failure; a write in the monitor tick; a new config key; a migration if you add one). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- One notification per finish, also across a board restart: store the key (session and finish time); do not keep it in process memory only.
- The 5 s wait is a configured value with a replaceable clock. The check after 5 s reads the stored state again (still Done, not seen, not snoozed).
- Never send a real macOS notification from a test or from the preview: Ryan works on this Mac. Tests and the preview use a fake or logging sender; the report shows the logged title and body.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- The session path sits beside the card path and shares its senders; the card path's behaviour and tests do not change.
- If you need a migration, it is reversible and safe to run while the old code serves pages.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Add no second write to the session row in the status tick.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L finish-notify-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=finish-notify`, `TMPDIR=/private/tmp/finish-notify/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket adds no page element, so there is no try-it walkthrough. Prove the browser notification headless: start this worktree's server on `PORT=4834` against a scratch dev database (`foreman_finish_notify_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server name set as both sockets, stub `claude` and `pi` first on PATH, and a logging macOS sender. With headless Playwright and the Notification API stubbed in the page (permission granted, calls recorded): a coordinator that becomes Done gives one recorded browser notification with the right title and body after 5 s, its click goes to the session page, a reload gives none again, and a card notification still arrives as before. Save the script and its log in `/Users/ryanmessner/dev/foreman/builds/fm-2a4.6/evidence/`. Stop your preview by PID when you are done and say so in the report.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-2a4.6 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-2a4.6 --question "<question>" --text $'What: …\nPart of: fm-2a4, sessions attention\nFrom: found while building fm-2a4.6\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-2a4.6.md` has a test or named evidence, cited as file:line in the report.
- The headless browser proof above, with its log in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 95b1f58e65f3b2994348cb4ebeb593d64b4e63a7 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-2a4.6/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-2a4.6 --path /Users/ryanmessner/dev/foreman/builds/fm-2a4.6/report.md`. Then print FINISH-NOTIFY DONE alone on the last line.
