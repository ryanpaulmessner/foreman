You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/merge-retry, branch fix/merge-retry). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix fm-9i7: a merge card for a pull request whose head SHA already has a failed merge attempt never tries again. `Foreman.Merge.enqueue/3` inserts the `merge_actions` row with `on_conflict: :nothing` on remote, number and head SHA, and starts a job only when a row was inserted, so the second card returns the old failed row at once. It happened again on 2026-12-03 (PR 40: the first merge ran while GitHub still said mergeable "unknown", failed `not_mergeable`, and the second card failed at once with the same action). Also: the first attempt should not fail while GitHub's answer is "unknown".

## Read first
- `AGENTS.md`; `tickets/fm-9i7.md` (what happens, the fix, acceptance) and `tickets/fm-ua3.12.md` if it describes the same bug.
- `lib/foreman/merge.ex` and the files in `lib/foreman/merge/`, `lib/foreman/forge/github.ex` (the merge call near line 260 and how mergeable is read), the request machine doc `docs/machines/request.md`, and the merge tests.

## Tickets
fm-9i7 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: `Foreman.Merge.enqueue/3` and the merge job with a fake forge: a second merge request for the same head after a failed attempt runs a new job; a request for a head with a merging or merged action starts no second job; a mergeable state of unknown is polled (with an injected clock or sleep, a few tries over about 30 s) before the attempt fails.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 85e69f2eeea4aca8c3ce57ac8b805f1c0ceaed4c before printing the marker: Standards, Spec (fm-9i7) and Risk (it merges pull requests on GitHub; a double merge or a merge of the wrong head is the failure to rule out). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Keep the guard that one head SHA is merged at most one time: a retry is allowed only when the last action for that remote, number and head is failed. Prefer to reuse the declared machine's states; if the request or merge machine needs a new transition (failed to merging), declare it and regenerate its doc.
- The expected head SHA check stays: never merge a head other than the one on the card.
- No real GitHub call in tests; a fake forge only. Do not touch the board's database or restart the board.
- This is a one-off ticket with no epic.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L merge-retry-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=merge-retry`, `TMPDIR=/private/tmp/merge-retry/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-9i7 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-9i7 --question "<question>" --text $'What: …\nPart of: one-off bug fix\nFrom: found while building fm-9i7\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-9i7.md` has a test or named evidence, cited as file:line in the report.
- If a machine changed, its doc in `docs/machines/` is regenerated.
- Both acceptance lines of the ticket have tests, cited as file:line.
- Touched suites green; `mix precommit` failures equal the base's (compare against 85e69f2eeea4aca8c3ce57ac8b805f1c0ceaed4c with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-9i7/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-9i7 --path /Users/ryanmessner/dev/foreman/builds/fm-9i7/report.md`. Then print MERGE-RETRY DONE alone on the last line.
