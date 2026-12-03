You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/msg-queue, branch feat/msg-queue). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.3: the board's one message queue. Today only answer notes and relaunch notes wait in a queue (`queued_notes`); every other message (a card question, Send message, a note to all, a later CLI send) is typed at once or refused when the agent is busy. After this ticket any message to a live session can wait until the agent is idle and its prompt box is empty, is typed one time by the typing function, and ends in one named end state that the sender can read. This branch already holds the typing function (fm-jsa.2) and the new session status from the screen (fm-w7e.2), merged together by the coordinator.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.3.md` (the full ticket: table, machine, rules, acceptance) and its epic `tickets/fm-jsa.md`.
- `docs/specs/safe-send.md` (decisions 1, 2, 4, 5, 6, the state table and its rules, the hold times per kind, the known limit) and `docs/specs/safe-send.design.md`.
- On this branch: `lib/foreman/pane_typer.ex`, `lib/foreman/pane_typing.ex`, `lib/foreman/prompt_box.ex` (fm-jsa.1 and fm-jsa.2) and the report `/Users/ryanmessner/dev/foreman/builds/fm-jsa.2/report.md` (the call-site table and the result mapping); `lib/foreman/session_status.ex`, `lib/foreman/session_status_observer.ex`, `lib/foreman/agent_sessions.ex` (`observe_status`) and the report `/Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md` (the stored fields, signal names and events).
- The queue today: `lib/foreman/queued_note.ex`, `queued_notes.ex`, `queued_note_monitor.ex`, `docs/machines/queued_note.md`, `lib/foreman/session_resume.ex` (`note_or_queue`), and their tests.

## Tickets
fm-jsa.3 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the queue machine (one test per row of the spec's state table and per rule), `enqueue/5` and the claim rule with a fake typing function and a fake clock (claimed only when the target is idle or waits on a question in chat and no other message is being typed into that pane; hold times; expired; cancelled; session ended), the after-Enter watch (working within 10 s gives "sent, started", else "sent, not started"), the migration, a board restart in each state (nothing lost, nothing typed twice), and the existing answer-note and relaunch-note tests.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 87086d723087ee946e06f90ba98299534da4963b before printing the marker: Standards, Spec (fm-jsa.3) and Risk (a migration on a shared table, and it decides when the board types into agent panes). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The machine is the spec's table: waiting, typing, entered, sent and started, sent but not started, not entered, expired, cancelled, session ended, failed while typing. Map today's rows in the migration (queued to waiting, sending to typing, sent to sent and started, failed to failed while typing, withdrawn to cancelled) and say in the report how many rows of each state a real database could hold; the migration is reversible.
- The target's idle fact comes from the stored session status (fm-w7e.2), not from pane activity. fm-jsa.2 noted that slow typing made the old activity rule mark the session as working and hold back Enter: prove on a real scratch Claude that a 1900-byte message sent through the queue ends "sent, started" with the screen-based status.
- A message is typed at most one time. "not entered" and "failed while typing" are end states, never retried. Only a refusal before any key returns the message to waiting.
- The typing function does the last check inside its lock; the queue does not type by any other path.
- Answer notes and relaunch notes keep today's rules (they wait while their coordinator is ended and are typed when it resumes).
- This ticket produces `enqueue(target, sender, kind, text, hold)` and the end states. The pages and the CLI that use them are later tickets: no new page copy here beyond what today's queued-note line needs to keep working.
- Real-pane proof only in your scratch tmux server with scratch `claude` and `pi` sessions (Pi with `--no-session --model openai-codex/gpt-6-astra`). Ryan allowed the workspace trust prompt for scratch folders under /private/tmp today. Keep sessions short.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L msg-queue-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=msg-queue`, `TMPDIR=/private/tmp/msg-queue/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.3 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.3 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.3\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.3.md` has a test or named evidence, cited as file:line in the report.
- A real-pane run in the scratch server: a message queued for a working Claude waits, is typed after the turn ends, and ends "sent, started"; a message whose hold time ends first ends "expired" with nothing typed; a message for a pane with a draft stays waiting and the draft is unchanged. The log is in the evidence folder.
- The report has the table: state, what moves a message into it, what the sender sees, with the test for each row.
- Touched suites green; `mix precommit` failures equal the base's (compare against 87086d723087ee946e06f90ba98299534da4963b with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.3/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.3 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.3/report.md`. Then print MSG-QUEUE DONE alone on the last line.
