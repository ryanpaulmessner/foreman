You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/try-it-gate, branch fix/try-it-gate). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Fix two bugs in the try-it push gate (`Foreman.Requests.TryItGate`), in one branch.
1. fm-ekd: the gate must compare only the branch's own page change. A push of "tried commit + a merge of the base", where the base changed other page files, passes with the old try-it card. It is still refused when the base changed a page file that the branch also changes, and when the branch has a new page change of its own after the tried commit.
2. fm-6z5: when the local repo does not have the base commit, the gate fetches it (one `git fetch` of that remote, with a time limit) and compares again; if it still cannot compare, the refusal says in plain words: run `git fetch`, then ask again.

## Read first
- `AGENTS.md`; `tickets/fm-ekd.md` and `tickets/fm-6z5.md` (the full tickets).
- `lib/foreman/requests/try_it_gate.ex` and its tests; where `ask push` calls the gate and how a refusal reaches the CLI (`try_it_missing`, `try_it_diff_failed`); how the gate finds the base (open blocker PR head, else `merge_base`, else the forge default) and the repo's `try_it.paths`.

## Tickets
fm-ekd and fm-6z5 (files tracker). The coordinator claimed them. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at this seam: the gate's public function, with real git repos made in a temp folder (a remote, a clone, branches and merges). Cases: the three acceptance lines of fm-ekd; a criss-cross history (the base merged in two times); a base sha that is not in the local object store and is fetched; a base sha that cannot be fetched gives the refusal with the fetch text; a branch with no page change still needs no try-it.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 196532c56f41361f5d0cbf16cba5ed8edca40db8 before printing the marker: Standards, Spec (fm-ekd, fm-6z5) and Risk (this gate decides if a push needs Ryan's try-it: a wrong pass publishes a page he did not see; a `git fetch` inside a board request must not hang). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- When in doubt the gate refuses: a case it cannot decide needs a new try-it. Never pass a push because a git command failed.
- The fetch has a time limit and reads only; it never changes a branch or the worktree's files.
- The refusal codes stay (`try_it_missing`, `try_it_diff_failed`); only the message text of the second gets the fetch hint.
- No page changes, no migration, no machine change.
- No visible browser window, for any check: headless only. This ticket needs no browser.
- Use `psql -X` in scripts.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L try-it-gate-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=try-it-gate`, `TMPDIR=/private/tmp/try-it-gate/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
None: this change has no page. Do not start a preview.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-ekd "<milestone; next step>"` at milestones (and the same for fm-6z5); warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-ekd --question "<question>" --text $'What: …\nPart of: one-off, board bugs\nFrom: found while building fm-ekd\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-ekd.md` and `tickets/fm-6z5.md` has a test, cited as file:line in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against 196532c56f41361f5d0cbf16cba5ed8edca40db8 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-ekd/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-ekd --path /Users/ryanmessner/dev/foreman/builds/fm-ekd/report.md` and the same for fm-6z5. Then print TRY-IT-GATE DONE alone on the last line.
