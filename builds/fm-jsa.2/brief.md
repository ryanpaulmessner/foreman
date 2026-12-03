You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/one-typer, branch feat/one-typer). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.2: one typing function that every board path uses to type a line into an agent's pane. Today about eight paths type with `send-keys`, each with its own checks or none, so the board can type into Ryan's half-written draft, mix two messages, or press Enter on text it did not type. The function holds one lock per pane, checks just before the first key that the prompt box is empty, types, reads the box back, and presses Enter only when the box holds exactly the typed text. It never deletes text in a pane. No new waiting in this ticket: a text that cannot be typed is refused as today (the queue is the next ticket).

## Read first
- `AGENTS.md`; `tickets/fm-jsa.2.md` (the full ticket, with its notes) and its epic `tickets/fm-jsa.md` (non-goals, ask-first boundaries).
- `docs/specs/safe-send.md` (decisions 3 and 9, the state table and its rules, the known limit) and `docs/specs/safe-send.design.md`.
- From fm-jsa.1, on this branch: `lib/foreman/prompt_box.ex`, `lib/foreman/prompt_box/ansi.ex`, `test/fixtures/prompt_boxes/README.md`, and the report `/Users/ryanmessner/dev/foreman/builds/fm-jsa.1/report.md` (read all three rounds: the capture flags per client, the collapsed paste, the suggestion text).
- Every path that types today: search `send-keys` and `send_keys` in `lib/`. Expect `lib/foreman/session_tmux.ex`, `queued_notes.ex`, `queued_note_monitor.ex`, `coordinator_note.ex`, `card_ask.ex`, `card_message.ex`, `close_out_nag*.ex`, `session_controls.ex`, `session_resume.ex`, `session_model_resume.ex`, `session_fallback.ex`, `question_prompt.ex`, `chat_prompt.ex`, and their tests.

## Tickets
fm-jsa.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the typing function with a fake tmux runner that scripts the screen between steps (one test per result: entered, not entered, refused before any key, failed while typing; one per rule in the ticket), the per-pane lock with two real processes, each call site (it calls the function and maps the result to its existing outcome), and a check that lists the allowed `send-keys` call sites in `lib/`.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against d977a5fac0fbbd4b2ac5c8943406b87f2deb1b9c before printing the marker: Standards, Spec (fm-jsa.2) and Risk (it types into live agent panes, and it changes every path that does). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Capture flags: Claude needs `capture-pane -p -e` for the box read; Pi needs the plain capture. A plain Claude capture with visible text is "cannot read".
- Claude suggestion text: an empty Claude box can show grey suggestion text, and Enter on it submits the suggestion. So "empty" from the reader allows typing, but Enter is pressed only after the read-back equals the typed text; a read-back of empty, of a suggestion, or of mixed text means no Enter. Prove with the saved suggestion screen that typing replaces the suggestion and that no path presses Enter on a suggestion-only box.
- Long texts: a fast paste into Claude collapses to `[Pasted text #N]`, which cannot be read back. Find the typing pace or chunk size that keeps a 1900-byte text readable (fm-jsa.1 typed it "paced"), make it part of the function, and prove it on a real scratch Claude and a real scratch Pi. If no pace works, the result for such a text is "refused before any key", never a blind Enter; say so in the report.
- Order inside the lock: check empty, type, read back, compare, Enter. The idle check for queue messages is an input to the function (a fun or a flag), because other callers type while the agent works.
- Paths with their own checks (Continue: pane, pid and screen digest; model-pin: the footer wait; the Reply box; digit keys for options) keep those checks. Continue, model-pin and the nag gain the lock and the read before Enter. The Reply box and digit keys take the lock only.
- The lock must not be held across a long wait: it covers one type-and-enter. It is per pane and works across the board's processes. Say how it behaves on a board restart.
- Results map to what each caller reports today; no new copy on pages in this ticket, and no new waiting.
- Real-pane proof happens only in your scratch tmux server with scratch `claude` and `pi` sessions (Pi with `--no-session --model openai-codex/gpt-6-astra`; never an Anthropic model in Pi). Keep them short. Never type into, or capture from, a pane on the default server or `-L foreman`.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L one-typer-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=one-typer`, `TMPDIR=/private/tmp/one-typer/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.2 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.2.md` has a test or named evidence, cited as file:line in the report.
- A real-pane run in the scratch server for Claude and for Pi: a short text and a 1900-byte text each end "entered" one time; a text sent while a draft is in the box ends "refused before any key" and the draft is unchanged; text added between typing and Enter ends "not entered" with no Enter. The log of that run is in the evidence folder.
- The report has a table of every typing call site: file:line, which checks it keeps, how each result maps to its old outcome.
- Touched suites green; `mix precommit` failures equal the base's (compare against d977a5fac0fbbd4b2ac5c8943406b87f2deb1b9c with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.2/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.2 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.2/report.md`. Then print ONE-TYPER DONE alone on the last line.
