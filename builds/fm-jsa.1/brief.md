You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/box-reader, branch feat/box-reader). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.1: the prompt checks for Claude Code and Pi return the text that is in the prompt box (or empty, or "cannot read"), plus a compare function for two texts. Today they answer only empty or not empty. The next ticket uses this to check that the box is empty before it types and that the box holds exactly the sent text before it presses Enter. Nothing on the board changes in this ticket.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.1.md` (the full ticket: what to build, interfaces, acceptance) and its epic `tickets/fm-jsa.md` (non-goals and ask-first boundaries).
- `docs/specs/safe-send.md` (decision 3 and the known limit) and `docs/specs/safe-send.design.md`.
- `lib/foreman/session_prompt.ex`, `lib/foreman/question_prompt.ex`, `lib/foreman/session_tmux.ex`, `lib/foreman/queued_notes.ex`, `lib/foreman/coordinator_note.ex` (today's prompt checks and who calls them) and their tests.

## Tickets
fm-jsa.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the Claude reader and the Pi reader against saved screens (text, empty, cannot read), the compare function (joined rows, runs of spaces and line breaks count as one space), and the existing empty-prompt checks on all saved screens (same answers as before).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 before printing the marker: Standards and Spec (fm-jsa.1). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The readers are pure functions of the screen text.
- Saved screens must be real. Start real `claude` and `pi` sessions in your scratch tmux server in a scratch folder under /private/tmp; type the drafts with `tmux -L box-reader-scratch send-keys -l` and do not press Enter on the long draft. Capture with `capture-pane` (try with and without `-J` and say which the reader needs). Record the Claude Code and Pi versions with the screens. Keep these sessions short; they use Ryan's tokens. No text from Ryan's live sessions goes into a saved screen.
- Start `pi` in the scratch pane with `--no-session` and the model `openai-codex/gpt-6-astra`; never an Anthropic model in Pi.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L box-reader-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=box-reader`, `TMPDIR=/private/tmp/box-reader/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.1 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.1.md` has a test or named evidence, cited as file:line in the report.
- The saved-screen folder has, for Claude and for Pi: an empty box, a short draft, a draft of about 1900 bytes over several rows, a permission dialog, a question with options; the report lists how each was captured.
- Touched suites green; `mix precommit` failures equal the base's (compare against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2 with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.1 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.1/report.md`. Then print BOX-READER DONE alone on the last line.
