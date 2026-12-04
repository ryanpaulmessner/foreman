You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/send-cli, branch feat/send-cli). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-jsa.7: `foreman send <session> "<text>" [--timeout <s>] [--wait]` for agents. The command puts a message in the board's queue for a live session found by its registered name and waits for its end state (default hold 60 s). The board finds the sender by its registered session name and allows only: a coordinator to its builds and to other coordinators; a build to its own coordinator. The typed text starts with the tag `[foreman from <sender>; reply with: foreman send <sender> "<text>"]`. Results use the result kinds and exit codes of the CLI spec plus one code for each message end state.

## Read first
- `AGENTS.md`; `tickets/fm-jsa.7.md` (the full ticket) and its epic `tickets/fm-jsa.md` (non-goals and ask-first boundaries).
- `docs/specs/safe-send.md` (decisions 7 and 8) and `docs/specs/safe-send.design.md`; the CLI spec `docs/specs/cli-truth.md` or the spec that `tickets/fm-y8g.md` names (result kinds, exit codes, the help table).
- Your base is the branch of the ticket before this one (Send message on the session page, not merged yet). Reuse its parts: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.5/report.md`, `lib/foreman/queued_notes.ex` (`enqueue`, kinds, hold times, end states, the sender tag), `lib/foreman/session_messages.ex`.
- The CLI source and its tests in this repo, and how `foreman ask` finds the calling session (registered name, `FOREMAN_SESSION`); the result kinds and exit codes built by fm-y8g.4 (`/Users/ryanmessner/dev/foreman/builds/fm-y8g.4/report.md` if it exists). `lib/foreman/pane_typer.ex` is the one function that types.

## Tickets
fm-jsa.7 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the board endpoint (allowed and refused sender/target pairs; unknown or ended target; text size 1 to 2000 bytes with the tag), the queue (sent started; expired after the timeout with nothing typed later; session ended), and the CLI (exit code and output for each end state; `--wait` returns the next idle or waiting state; `foreman help send`).
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against a72a5c31b1b321d01095b6e0f808910994c73ec0 before printing the marker: Standards, Spec (fm-jsa.7) and Risk (a new public CLI command and API; one agent types into another agent's pane; permissions between sessions). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- Use `psql -X` in scripts. Ryan allowed the workspace trust prompt for scratch folders under /private/tmp on a scratch tmux server, if you need a real Claude there.
- The coordinator merges main into your branch before the try-it; keep changes to shared files (row actions, the layout, app.css) small.
- All typing goes through the message queue and `Foreman.PaneTyper`; this ticket adds no new way to type. A message is typed at most one time.
- The permission rule is the ticket's and is checked on the board, not in the CLI. The sender is the session the board finds for the caller; a caller cannot name another sender.
- The exit codes follow the scheme of the CLI spec. Give each message end state its own code and put them in the CLI's exit-code table and help.
- The command never types by itself and never calls tmux: only the board's queue types.
- Do not install the CLI to ~/.local/bin and do not edit skills in ~/dev/utils/skills: report the text the `foreman` skill needs for this command.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L send-cli-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=send-cli`, `TMPDIR=/private/tmp/send-cli/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
This ticket changes no page; take no screenshots and write no walkthrough. For the live proof, start this worktree's server on `PORT=4829` against a scratch dev database (`foreman_send_cli_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L send-cli-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Run the CLI built from this worktree with `FOREMAN_URL=http://127.0.0.1:4829` against it: a coordinator sends to its idle build (exit 0, the tagged text is in the pane), a busy build past the timeout (expired, nothing typed later), a refused pair, and `--wait`. Save the commands and outputs in `/Users/ryanmessner/dev/foreman/builds/fm-jsa.7/evidence/`. Stop your preview and scratch tmux by PID when you are done, and say so in the report.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-jsa.7 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-jsa.7 --question "<question>" --text $'What: …\nPart of: fm-jsa, one safe way to type into a pane\nFrom: found while building fm-jsa.7\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-jsa.7.md` has a test or named evidence, cited as file:line in the report.
- The live proof above, with the commands and outputs in the report.
- Touched suites green; `mix precommit` failures equal the base's (compare against a72a5c31b1b321d01095b6e0f808910994c73ec0 with comm; the known list of main is also in `/private/tmp/main-health/a.txt`).
Work until every item above holds. Hand off early only near your context limit (above about 85% used), at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-jsa.7/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-jsa.7 --path /Users/ryanmessner/dev/foreman/builds/fm-jsa.7/report.md`. Then print SEND-CLI DONE alone on the last line.
