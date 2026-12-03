You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/ask-waits, branch feat/ask-waits). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.4: Ask on a card waits and sends. Today, when Ryan asks a question about a card and the asking session is busy, the board refuses ("prompt busy") and he must try again later. With the message queue (on main now) the question waits: the card shows "Waiting to send: <session> is working." with Cancel, the board types it when the session is idle and its prompt box is empty, and the card then shows what happened. The waiting state is stored in the queue, so a reload and a board restart keep it.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.4.md` (the full ticket with the exact copy) and its epic `tickets/fm-jsa.md`.
- `docs/specs/safe-send.md` (decisions 2, 4, 5 and 6; the end states and their copy; the hold times) and `docs/specs/safe-send.design.md` (the UI states table and the review findings). The mockup https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe may not be reachable for you.
- On main: `lib/foreman/queued_notes.ex` (`enqueue/5`, `get/1`, the claim rule), `lib/foreman/queued_note.ex` (the ten states), `docs/machines/queued_note.md`, `lib/foreman/pane_typer.ex`, and the report `/Users/ryanmessner/dev/foreman/builds/fm-jsa.3/report.md` (the states table: what moves a message into each state and what the sender learns).
- The card Ask path today: `lib/foreman/card_ask.ex` and `docs/machines/card_ask.md` (the page-only card-ask state that this ticket replaces), `lib/foreman/card_messages.ex`, `lib/foreman/card_panel.ex`, the Needs you LiveView and the open card component (the thread, the Ask button, the result lines, the snooze line from the card snooze ticket), `lib/foreman_web/components/note_line.ex`, and their tests. The old ticket `tickets/fm-zgd.17.6.md` that this replaces.

## Tickets
fm-jsa.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: Ask with a fake typing function and a fake clock (a busy session puts one card-question message in the queue and shows the waiting line; Cancel puts the text back in the box and cancels the message; a second Ask while one waits is refused with clear copy; when it is sent the question shows in the thread as today), each end state's line on the card (sent and started; "Sent. <session> did not start to work on it." with Focus terminal; "Not sent: <session>'s prompt had other text. The question is in its prompt box without Enter." with Focus terminal in the error style; session ended with the text in the copy field), a card answered or closed while a question waits (cancelled, and the thread says "Not sent: the card was answered first."), and a reload and a board restart in the waiting state.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against f286ded45dd2bac4e9ea7577156cccae4f844be9 before printing the marker: Standards, Spec (fm-jsa.4) and Risk (it changes code that every session depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `QueuedNotes.enqueue/5` with the card-question kind; do not type by any other path. The page-only card-ask machine state for "held" is replaced by the queue's stored state; keep the `card_ask` machine only for what is truly page state, and regenerate its doc.
- Copy is in the ticket and the spec; use it exactly. One waiting question per card.
- A rule-made session-waiting card (another branch, merging soon) has no Ask button; do not add one. A snoozed card can still have a waiting question; say what the card shows then.
- The idle fact comes from the stored session status. Real check in your scratch tmux server with a real Claude (Ryan allowed the workspace trust prompt for scratch folders under /private/tmp today): Ask while Claude works shows the waiting line, and the question is typed and entered after the turn ends; Ask while a draft is in the box stays waiting and the draft is unchanged; Cancel returns the text.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L ask-waits-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=ask-waits`, `TMPDIR=/private/tmp/ask-waits/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4822` against a scratch dev database (`foreman_ask_waits_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L ask-waits-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed pending cards asked by live sessions, one per state: a question waiting (with Cancel), sent and started, sent but not started, not entered, session ended, and "the card was answered first" in a closed card's thread. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900, 820x1180 and 390x844, light and dark, before your change (the refused Ask) and after it. Look at each image. Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.4 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.4.md` has a test or named evidence, cited as file:line in the report.
- Screenshots of every state named above at both widths and themes, each looked at, with paths in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against f286ded45dd2bac4e9ea7577156cccae4f844be9 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.4 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.4/report.md`. Then print ASK-WAITS DONE alone on the last line.
