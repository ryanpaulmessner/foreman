You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/prompt-reader, branch fix/prompt-reader). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix fm-jsa.9: the prompt box reader cannot read a Claude Code 2.1.336 prompt box in two common cases, so the board's message queue holds every message to that session (it types nothing, which is safe, but the message can wait for a long time). Case 1: the startup notice has an OSC 8 hyperlink and the ANSI decoder refuses any escape that is not SGR. Case 2: the suggestion (placeholder) text is dim, but its first letter is drawn in reverse video as the cursor, at startup ("Try ...") and after a normal reply (the next-prompt suggestion). After the fix both screens read as an empty box with a suggestion, and real typed text still reads as typed text.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.9.md`; `docs/specs/safe-send.md` (the rule that the board types only into a box it has read as empty; do not edit specs).
- The reader: `lib/foreman/prompt_box.ex` and its Ansi decoder, `lib/foreman/pane_typer.ex`, their tests and fixtures (`test/fixtures/`, for example `claude-placeholder-ansi.txt`), and the report of the ticket that added the dim-suggestion rule: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.2/report.md` (and later rounds in that folder).
- The evidence from the build that found this: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/evidence/live-screen.txt`, `debug-ready.exs`, `live-delivery-1.log`, and "New finding" in `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/report.md`.

## Tickets
fm-jsa.9 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd`: first capture real screens as fixtures (with `capture-pane -p -e`, from your own scratch Claude): the startup notice with the hyperlink, the startup "Try" placeholder, a next-prompt suggestion after a reply, and for contrast real typed text with the cursor on its first letter, in the middle and at the end, and an empty box with the cursor only. Each fixture gets a failing test before the fix. All existing fixtures must read as before.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against fe9f730a98da8c381bd48d9b26229e1366425569 before printing the marker: Standards, Spec (fm-jsa.9) and Risk (a wrong read here makes the board type into a box that holds Ryan's own text). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Fail closed stays the rule: when the reader is not sure, it returns cannot_read and nothing is typed. The fix may only add cases that are proved by a real captured screen.
- A reverse-video first grapheme followed by only dim text is the cursor on a suggestion: the box is empty. A reverse-video grapheme followed by normal-intensity text is typed text. Text that is partly dim and partly normal is not a suggestion: cannot_read or typed, never empty.
- OSC 8 hyperlink sequences are stripped by the decoder (the link text stays). Any other unknown escape still makes the screen unreadable.
- No change to when or how the board types; only the reader and its decoder change.
- Prove it end to end one time on a real scratch Claude: a queued message is typed while the suggestion shows, and is not typed while your own draft text is in the box. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server; a scratch Claude needs its own CLAUDE_CONFIG_DIR and may need a login: if it does, ask on a board card (see Build loop), as the fm-jsa.5 builder did.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L prompt-reader-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=prompt-reader`, `TMPDIR=/private/tmp/prompt-reader/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None: this ticket changes no page. No preview, no screenshots, no walkthrough.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.9 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.9 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.9\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.9.md` has a test or named evidence, cited as file:line in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against fe9f730a98da8c381bd48d9b26229e1366425569 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.9/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.9 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.9/report.md`. Then print PROMPT-READER DONE alone on the last line.
