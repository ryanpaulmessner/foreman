You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/send-waits, branch feat/send-waits). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.5: Send message on the session page waits and sends. Today Send is on only for an idle session or one that waits on a question, and it types at once. After this ticket Send is on for every live session; when the session cannot take the message yet, the page shows "Waiting to send: <session> is working." with Cancel, the box is off until the message is sent or cancelled, and the board's message queue types the text when the session is free. The result lines are the same as on a card.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.5.md` (the full ticket) and its epic `tickets/fm-jsa.md` (non-goals and ask-first boundaries).
- `docs/specs/safe-send.md` and `docs/specs/safe-send.design.md`. Mockup links may not be reachable for you; then the spec's UI states table and the design pack are the reference.
- The ticket before this one did the same for Ask on a card; follow its shape and reuse its parts: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md`, `lib/foreman_web/components/card_question_line.ex` (the result lines), `lib/foreman/queued_notes.ex` (`enqueue/5`, kinds, hold times, end states, `run/1`), `lib/foreman/card_ask.ex`, and `test/foreman/card_question_queue_test.exs`.
- The session page: `lib/foreman_web/live/session_live.ex` (Send message, its "Not available now" reasons, the rule-card panel), `lib/foreman_web/session_state.ex`, `lib/foreman/pane_typer.ex` (the one function that types), and their tests.

## Tickets
fm-jsa.5 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the queue (a Send message row waits while the session works and is typed one time when it is idle with an empty box; Cancel; one waiting message per session), and LiveView tests on the session page, one per state: empty, waiting (with Cancel; the box is off), sent ("Sent <time> ago." for 10 s, then empty; use a fake clock or a short configured time), sent not started, not entered, session ended. Cancel puts the text back in the box.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against fe9f730a98da8c381bd48d9b26229e1366425569 before printing the marker: Standards, Spec (fm-jsa.5) and Risk (the board types into agent panes). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- All typing goes through the message queue and `Foreman.PaneTyper`; this ticket adds no new way to type. A message is typed at most one time.
- The result line component is shared with the card: do not copy it. Same copy for the same state.
- A session that shows a permission dialog or a question with options (a rule-made wait) keeps today's rule: the page says to answer in the terminal. Read the spec for what Send does there, and say in the report what you built.
- The hold time for a Send message is the spec's (no limit unless the spec says otherwise); the session ending closes the message as "session ended".

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L send-waits-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=send-waits`, `TMPDIR=/private/tmp/send-waits/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4826` against a scratch dev database (`foreman_send_waits_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L send-waits-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed sessions for each state of the Send message area: empty (idle session), waiting (working session), sent, sent not started, not entered, session ended; and one real idle scratch Claude (as the ticket before did) so one message goes through the real queue into a real pane. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/walkthrough.json`, record it against the preview, and leave the preview running for the coordinator. Record every PID and its start time in the report; stop nothing but your own PIDs, by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.5 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.5 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.5\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.5.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against fe9f730a98da8c381bd48d9b26229e1366425569 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.5/report.md: what changed, evidence, a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.5 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.5/report.md`. Then print SEND-WAITS DONE alone on the last line.
