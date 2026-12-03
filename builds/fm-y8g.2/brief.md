You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/cli-confirm, branch feat/cli-confirm). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-y8g.2: for the card commands (ask, ask update, withdraw, card-reply, answer, epic events), a reply timeout is confirmed by sending the same request with the same request id again, inside a 40 s total budget. The board already keeps a receipt per request id and returns the stored result for a repeat. Today the CLI gives up after 2 s and the agent cannot tell if its card exists; fm-y8g.1 (already on this branch) made that case end `unknown`. After this ticket a slow board ends `saved` in most cases, and `unknown` only when the budget ends.

## Read first
- `AGENTS.md`; `tickets/fm-y8g.2.md` (the full ticket) and its epic `tickets/fm-y8g.md` (non-goals and ask-first boundaries).
- `docs/specs/cli-truth.md` (decisions 3, 4 and 5; the command groups table; the note that the board's own transaction limit is 35 s and that no receipt is stored for a 404 or 503) and `docs/specs/cli-truth.design.md`.
- From fm-y8g.1, on this branch: `lib/foreman/delivery_machine.ex`, `lib/foreman/cli_transport.ex`, `test/foreman/cli_results_test.exs`, `test/foreman/delivery_machine_test.exs`, and the report `/Users/ryanmessner/dev/foreman/builds/fm-y8g.1/report.md`.
- The board side of receipts: search `agent_receipts` in `lib/` and its tests, to know exactly what a repeat of a request id returns.

## Tickets
fm-y8g.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the delivery machine (one test per transition in the ticket's diagram, and the invalid ones), the transport with a fake board that answers late, never, or with each status, a fake spool and a fake clock (no real 40 s sleeps in tests), and one test with the real board endpoint in the test app that a repeat of a request id makes one card and returns the stored result.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 82c9e5065fae30e4684efb9575cfa2b3e964e6ed before printing the marker: Standards and Spec (fm-y8g.2), plus Risk (it changes a wire and output format that every agent reads). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Never make a new request id for a resend. Never resend a group B or group C command or a read.
- The budget is total wall time for the command, 40 s, and the command must end inside it (R5). Time comes from an injected clock so tests do not sleep.
- No exit code changes in this ticket (that is fm-y8g.4). Keep the `warning` key and the read results as fm-y8g.1 left them.
- Do not install the CLI (`~/.local/bin/foreman` stays as it is). Never test against the live board on port 4747.
- A parallel ticket (fm-y8g.3, token and HTTP status results) will change `classify` in the transport later; keep your change to the confirming path so the two merge.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L cli-confirm-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=cli-confirm`, `TMPDIR=/private/tmp/cli-confirm/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page. No browser check is needed.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-y8g.2 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-y8g.2 --question "<question>" --text $'What: …\nPart of: fm-y8g, a CLI that tells the truth\nFrom: found while building fm-y8g.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-y8g.2.md` has a test or named evidence, cited as file:line in the report.
- The generated machine doc in `docs/machines/` is regenerated and matches the code.
- The report says what a repeat returns for each board answer (200, 409, 422, 404, 503) with the test that proves it.
- Touched suites green; `mix precommit` failures equal the base's (compare against 82c9e5065fae30e4684efb9575cfa2b3e964e6ed with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-y8g.2/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-y8g.2 --path /Users/ryanmessner/dev/foreman/builds/fm-y8g.2/report.md`. Then print CLI-CONFIRM DONE alone on the last line.
