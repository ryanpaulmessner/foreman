You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/status-monitor, branch feat/status-monitor). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's. This is round 2 of ticket fm-w7e.2: a first builder did most of the work and stopped on a wrong assumption in the spec. You continue from its work.

## Goal
Finish fm-w7e.2: the session monitor uses the status decision function for Claude sessions, and the status is right on a real Claude Code in tmux. Round 1 built the monitor integration (committed on this branch as a WIP commit) but found that Claude Code 2.1.335 in tmux keeps the title `✳ …` while it works and while it is idle, so the title cannot tell the two apart. Ryan approved the redesign on 2026-12-03 (card 13cc2aeb, "Use the screen"): working and idle come from the screen.

## The approved signal contract (spec decision 1, changed 2026-12-03)
1. A fresh agent report: its state (as built).
2. Working: the live bottom of the screen shows that a turn runs. Either the footer under the prompt box holds "esc to interrupt", or the line above the prompt box is the spinner line with its timer (for example `· Percolating… (2m 17s · ↓ 2.6k tokens)`). This is a rule in the rules file with state working. A title that starts with a spinner glyph still counts as working (Claude shows it only outside tmux).
3. Waiting: a prompt rule matches the live bottom of the screen (as built).
4. Idle: the prompt box is on screen and no working rule and no prompt rule matches; two reads in a row (as built for idle).
5. All other cases: the activity rule with the 120 s quiet time. This includes a Claude pane whose screen shows no prompt box.
The `✳` title is no longer a signal for idle. Stored signal names: `report`, `rule` (a prompt rule or the working rule, with its rule id), `screen` (idle from the prompt box), `title` (spinner title only), `activity`.

## Read first
- `AGENTS.md`; `tickets/fm-w7e.2.md`; `docs/specs/session-status.md` (decision 1 and the section "Change on 2026-12-03") and `docs/specs/session-status.design.md`.
- Round 1's report: `/Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report.md`, and its evidence `evidence/title-contract-blocker.md`, `evidence/real-claude-latency.py` and the two real-Claude logs in the same folder. Reuse its probe.
- The code on this branch: `lib/foreman/session_status.ex`, `lib/foreman/session_status_rules.ex`, `priv/session_status_rules.json`, `test/fixtures/session_status/` (from fm-w7e.1), and round 1's `lib/foreman/session_status_observer.ex`, the confirmation machine, `lib/foreman/agent_sessions.ex` (`observe_status`), `lib/foreman/session_monitor.ex`, and `test/foreman/session_status_monitor_test.exs`.
- `lib/foreman/prompt_box.ex` exists on main (ticket fm-jsa.1) but not on this branch; do not depend on it. Find the prompt box with the same idea (the last two plain rule lines near the bottom, the prompt glyph on the first row between them), in the rules module.

## Tickets
fm-w7e.2 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report. The board shows a wrong stage for this ticket (a known board bug); a refused `foreman progress` or `foreman report` event is expected and is not your problem.

## Skills
- `tdd` at these seams: the decision function (the new order; one test per signal; the `✳` title alone no longer gives idle), the working rule against real saved screens (match and no match), the capture rule in the monitor with the fake tmux runner, and the existing monitor tests adjusted to the new contract.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 7babea9cee3ad9f00543731031a976beae6b9001 (that is round 1 plus your work) before printing the marker: Standards, Spec (fm-w7e.2) and Risk (a migration on a shared table, and the process every session status depends on). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- Change `Foreman.SessionStatus.decide/1` and the rules to the contract above. Update `docs/session-status-decision.md` and `foreman session explain` output to match (signal names).
- Real saved screens, captured from real Claude Code in your scratch tmux server (never from a live pane): a turn that runs with only the spinner line, a turn that runs a tool (Bash that sleeps a few seconds), a turn that runs a subagent or a long thinking step if you can make one, an idle prompt box after a turn, an idle box that shows grey suggestion text, an idle box while a background shell runs (the footer then shows a shells count but no "esc to interrupt"), and a transcript that quotes the words "esc to interrupt" above an idle prompt box (must be idle). Record the Claude Code version with each.
- Capture rule in the monitor: read the screen of a Claude pane on a tick when its activity mark changed since the last capture, or when its last decision was working or is not yet confirmed. No capture for a pane whose mark did not change and whose status is confirmed idle or waiting. Keep the test that counts tmux commands per tick and state the new numbers.
- Idle needs two reads in a row; working and waiting apply on the first read (as built).
- The lifecycle machine does not change. Agent reports and the rule-made card are later tickets: no endpoint, no card.
- Known live bug, do not make it worse: Postgres deadlocks (40P01) between a session row update and a command's advisory lock. Round 1 kept the lock order and removed per-output updates; keep that.
- Round 1 left the PaneEnvironmentTest retry failing. Run it alone on the base commit 7babea9 and on your final tree, and say plainly whether your change causes it.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges (the WIP commit is the coordinator's). Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L status-monitor-scratch`), and kill only that server when you are done.
- Real Claude in the scratch server: Ryan allowed the workspace trust prompt for a scratch folder under /private/tmp on a scratch server today for another build; accept it the same way and say so in the report. Keep sessions short; they use Ryan's tokens. Use an isolated Claude config directory as round 1 did.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=status-monitor`, `TMPDIR=/private/tmp/status-monitor/`, and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. The test database exists from round 1; run `MIX_ENV=test mix ecto.migrate`.
- Round 1's baseline failure list is in the evidence folder (`baseline-tests.log`); compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- Use `psql -X` in scripts (Ryan's psql prints timing lines).
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs. On-screen text and docs: plain words, simplified technical English.

## Browser checks
Round 1 took the before and after screenshots of the Sessions page and a session page (paths in its report). Take the after set again only if your change alters what a page shows (for example the evidence word "screen"). Preview as round 1: `PORT=4812`, database `foreman_status_monitor_preview`, scratch config, scratch tmux server as both sockets. Record the server PID and stop it by PID.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-w7e.2 "<milestone; next step>"` at milestones; warnings and refusals never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-w7e.2 --question "<question>" --text $'What: …\nPart of: fm-w7e, session status you can trust\nFrom: found while building fm-w7e.2\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-w7e.2.md` has a test or named evidence, cited as file:line in the report.
- The real-Claude check passes on the isolated board with real Claude Code in the scratch tmux server: a session shows Working within 5 s of the start of a turn (a plain answer, a tool run, and a long turn of 60 s or more that stays Working the whole time), Idle within 10 s of its end, and Waiting at a permission dialog. The log is in the evidence folder with the times.
- A session whose only output is a clock or a spinner printed by a shell command inside an idle Claude is not held in Working.
- Touched suites green; `mix precommit` failures equal the base's.
- The report names the exact stored fields, the signal names, and the events fired per signal, for the tickets that build on them.
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md: what changed in round 2, the whole ticket's acceptance evidence (round 1 and 2), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-w7e.2 --path /Users/ryanmessner/dev/foreman/builds/fm-w7e.2/report-r2.md`. Then print STATUS-MONITOR DONE alone on the last line.
