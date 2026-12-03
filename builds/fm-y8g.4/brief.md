You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/cli-exit, branch feat/cli-exit). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-y8g.4: the card commands (group A) and `foreman wait` stop returning exit code 0 for every result. Ryan chose this on a card ("Yes, non-zero"). Each result kind gets the code in the table of spec decision 6, `wait` keeps polling for 60 s when the board does not have the id yet (a queued or unknown ask can land late), and `wait --any` exists. Groups B and C keep their exit codes.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.4.md` (the full ticket) and its epic `tickets/fm-y8g.md`.
- `docs/specs/cli-truth.md` (decisions 4, 6 and 7 with the exit code table; the command groups table) and `docs/specs/cli-truth.design.md`.
- On this branch from tickets 1 to 3: `lib/foreman/cli.ex`, `lib/foreman/cli_transport.ex`, `lib/foreman/request_wait.ex` and `docs/machines/request_wait.md`, `test/foreman/cli_results_test.exs` (the exit-code matrix that today proves "unchanged"), `test/foreman/cli_token_results_test.exs`, and the reports in `/Users/ryanmessner/dev/foreman/builds/fm-y8g.1/`, `fm-y8g.2/`, `fm-y8g.3/`.

## Tickets
fm-y8g.4 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: one table test that maps every result kind to its exit code for each group A command and for `wait` (and proves groups B and C and the reads other than `wait` keep their codes), the wait machine for `not_found_yet` (60 s with an injected clock, then exit 4) and for `--any`, and the built CLI for three end-to-end cases (saved, refused, still pending at the timeout).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 387376c13d46d61c229f04b17c0cf58e7dee7d8e before printing the marker: Standards and Spec (fm-y8g.4), plus Risk (it changes a wire and output format that every agent reads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The codes are exactly those of decision 6 and do not change after release: 0, 2, 3, 4, 5, 6, 7, 8, 9, 10 as the ticket lists them.
- A declined card is a final answer: `wait` exits 0 for every final state and the caller reads `state`.
- The request id is printed for every `ask` result that has one, also with a non-zero code.
- The wait change sits on the declared `request_wait` machine; regenerate its doc.
- Scripts in the skills repo call the CLI and expect 0 today; that repo changes in its own ticket (sk-tw7). List in the report every place in THIS repo (lib, scripts, tests, docs, deploy) that runs `foreman ask` or `foreman wait` and depends on the exit code, and fix those here.
- Do not install the CLI. Never test against the live board on port 4747.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L cli-exit-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=cli-exit`, `TMPDIR=/private/tmp/cli-exit/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.4 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.4 --question "<question>" --text $'What: …\nPart of: fm-y8g, a CLI that tells the truth\nFrom: found while building fm-y8g.4\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-y8g.4.md` has a test or named evidence, cited as file:line in the report.
- The generated machine doc in `docs/machines/` is regenerated and matches the code.
- The report has the table: kind, exit code for a group A command, exit code for `wait`, with the test for each row.
- Touched suites green; `mix precommit` failures equal the base's (compare against 387376c13d46d61c229f04b17c0cf58e7dee7d8e with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.4/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.4 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.4/report.md`. Then print CLI-EXIT DONE alone on the last line.
