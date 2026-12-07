You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/ask-proof, branch check/ask-proof). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Do the scratch-board half of fm-y8g.6, the outside check of the epic "a CLI that tells the truth". Write a script that sends 20 `foreman ask` calls in a row (this worktree's CLI) and counts: cards saved in the database, duplicates, and `not_saved` or "unavailable" results. Run it against a scratch board in this worktree with an injected reply delay (the board saves the card but answers late, the case of the old bugs), and show 20 asks, 20 cards, no duplicate, no `not_saved`. The script must also be able to run against another board by URL and token file, with a ticket id and a clear cleanup (it withdraws the cards it made), because the coordinator runs it later against the live board. Do not run it against the live board yourself. If the run shows a bug, fix it with a test (smallest fix) and run again.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.6.md` and its epic `tickets/fm-y8g.md`; `docs/specs/cli-truth.md` (decision 10 and the outside acceptance check) and `docs/specs/cli-truth.design.md`.
- The tickets this proof closes, for the failure each one names: `tickets/fm-nqk.md`, `tickets/fm-ua3.14.md`, `tickets/fm-ua3.16.md`, `tickets/fm-vg2.md`, `tickets/fm-ua3.8.md`, and acceptance item 2 of `tickets/fm-hwc.md`.
- The earlier reports of the epic in `/Users/ryanmessner/dev/foreman/builds/fm-y8g.1/` to `fm-y8g.5/` (how asks get named results, and how earlier builds injected a reply delay in tests).

## Tickets
fm-y8g.6 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `verify-before-claiming` before writing the report.
- `tdd` only if you fix a bug: a failing test first at the seam the bug is in.
- `code-review` on your own diff against 818ad5ac8d0830e746f7db5b0e259dabcb986063 before printing the marker: Standards and Spec (fm-y8g.6). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The script lives in the repo where the house keeps such scripts (look for the existing place; do not add a JavaScript package setup). It prints one summary line a person can read and a JSON result, and exits non-zero when a count is wrong.
- The reply delay is injected in the scratch board only, by a switch that cannot be on in the live board by accident (an environment variable read in dev/test config is fine; say in the report how it is guarded). If earlier builds already have such a seam, reuse it.
- Cover each named old failure with at least one case in the scratch run: a late reply (card saved, reply after the old 2 s limit), a large `review_ui --video` ask, a missing or rejected token (the result must say so, not "unavailable"), and exit codes on refusal.
- No visible browser window, for any check: headless only (verify ui, walkthrough record, headless Playwright). Ryan cannot work while test windows take focus.
- Never send a real macOS notification from a test or a preview: use a logging sender or `board.os_notifications = false`.
- Do not run `pgrep -fl` or `ps -E` on agent processes. Use `ps -p <pid> -o pid=,lstart=,comm=`.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No asks to the live board (http://127.0.0.1:4747) from the script, tests or a preview, except your own build-time questions (Build loop).
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L ask-proof-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=ask-proof`, `TMPDIR=/private/tmp/ask-proof/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None needed. Start the scratch board on `PORT=4848` with `FOREMAN_ROLE=all` against a scratch dev database (`foreman_ask_proof_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp with a scratch repo and ticket, its own token file, and a scratch tmux server (`tmux -L ask-proof-scratch`) set as both sockets. Stop it by PID when you are done and say so in the report.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.6 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.6 --question "<question>" --text $'What: …\nPart of: fm-y8g, CLI truth\nFrom: found while building fm-y8g.6\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Scratch board with delay: 20 asks, 20 cards, no duplicate, no `not_saved`; the run log and the JSON result are in `/Users/ryanmessner/dev/foreman/builds/fm-y8g.6/evidence/`.
- A case for each named old failure, with its output in the report.
- The report gives the exact command line for the live run (URL, token file variable, ticket id, cleanup) and, for each of the five tickets and fm-hwc item 2, the sentence to use as close reason.
- If you changed product code: touched suites green; full-suite failures equal the base's (compare against 818ad5ac8d0830e746f7db5b0e259dabcb986063 with comm; the known list of main is in `/private/tmp/main-health/a.txt`). `mix precommit` stops at `foreman.hygiene` on main because of `tickets/fm-4sj.md`; that is known, do not fix it.
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.6/report.md: what you built, the runs, evidence, the live-run command, close reasons, review findings per axis, anything open, every PID you started and stopped. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.6 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.6/report.md`. Then print ASK-PROOF DONE alone on the last line.
