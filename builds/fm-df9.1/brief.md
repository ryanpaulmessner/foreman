You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/shared-reader, branch feat/shared-reader). A coordinator session (foreman) dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
Build fm-df9.1: move the pane reader's working steps to one shared place. The reader machine (`Foreman.PaneReader`) is declared in one module, but its timer, its tmux capture and its save of the last screen are private to the session page, so nothing else can show a session's live output. The next ticket adds a peek panel that shows one session's output over any page; it needs the same steps with its own "the output is shown" fact. After this ticket the session page's output tab uses the shared steps and behaves exactly as before. Nothing new shows on a page.

## Read first
- `AGENTS.md`; `tickets/fm-df9.1.md` (the full ticket) and its epic `tickets/fm-df9.md` (non-goals and ask-first boundaries: a visible change to the output tab is not allowed).
- `docs/specs/sessions-navigation.md` (decision 1, the reader paragraph) and `docs/specs/sessions-navigation.design.md` (the pane reader diagram).
- `lib/foreman/pane_reader.ex` and `docs/machines/pane_reader.md`, `lib/foreman_web/live/session_live.ex` (the reader effects, about lines 484 to 534, and `terminate`), `lib/foreman/pane_capture.ex`, `lib/foreman/session_capture.ex`, `lib/foreman/session_captures.ex`, `lib/foreman/grid_reader.ex` and `grid_output.ex` (how the grid reads panes today; say in the report if it can use the shared steps later, but do not change it), and the output tab's tests.

## Tickets
fm-df9.1 (files tracker). The coordinator claimed it. Do not create or close tickets; report new work in your report.

## Skills
- `tdd` at these seams: the shared steps with a fake tmux runner (a user reads one time per second only while its "shown" fact and the tab's "visible" fact are true, and stops within 2 s when either goes false; two users on two panes do not affect each other; the last screen is saved as today), and the existing output tab tests, which must pass unchanged.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 07ce45baad83becf8ea769d8ac89862e41eb204e before printing the marker: Standards, Spec (fm-df9.1) and Risk (it moves code that every session page runs). Run the axes one after another; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
- The spec and the design pack are approved by Ryan. Build this ticket only; later tickets of the epic build on the interfaces the ticket names, so keep those shapes.
- Stateful behaviour goes on declared `Foreman.Fsm` machines, never an ad hoc status field. If you change a machine, regenerate its doc in `docs/machines/`.
- Anything in the epic's "Ask-first boundaries" needs a board card first (see Build loop).
- The reader machine does not change. Only who runs its effects changes.
- No visible change on the session page. Do not edit the output tab's existing tests; if one must change, stop and say why in the report.
- A pane is never read faster than one time per second, and never for a user that is not shown and visible.
- Shape the shared place so a second LiveView process (the peek panel, its own process on the board) can use it for another pane at the same time as a session page. Say in the report what the peek must call.
- Another ticket (saving the last screen while a session runs) will later touch the save step; keep the save step in one small function.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L shared-reader-scratch`) for anything else, and kill only that server when you are done.
- **Stop processes by PID only.** Never `pkill -f`, `killall` or a pattern kill.
- Tests: `MIX_TEST_PARTITION=shared-reader`, `TMPDIR=/private/tmp/shared-reader/` (make it; a path with no symlink), and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` is the version in `.tool-versions` if the repo has one.
- The base has known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots, start this worktree's server on `PORT=4815` against a scratch dev database (`foreman_shared_reader_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp, a scratch tmux server (`tmux -L shared-reader-scratch`) set as both sockets, and stub `claude` and `pi` first on PATH. Seed one live session whose pane prints a line each second and one ended session with a saved screen. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) at 1440x900 and 820x1180, light and dark, of the session page's output tab before your change and after it: the two sets must show the same page. Also prove live output still updates (two captures a few seconds apart) and that reading stops when the tab is hidden (count the tmux captures in the scratch server). Record the server PID and stop it by PID when done.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-df9.1 "<milestone; next step>"` at milestones; warnings never block work.
For a build-time question you cannot answer, run `foreman ask decision fm-df9.1 --question "<question>" --text $'What: …\nPart of: fm-df9, sessions navigation\nFrom: found while building fm-df9.1\nWhy now: …' --option "<A>" --option-detail "<A>=<what happens>" --option "<B>" --option-detail "<B>=<what happens>" --recommendation "<A>"` directly, then `foreman wait <returned-request-id> --timeout 7200` in your shell. Resume only with `state: answered`. Keep the ID and re-wait after a timeout. If `ask` prints a `request_id` with a warning, wait on that id; never ask the same question twice.

## Done when
- Every acceptance line in `tickets/fm-df9.1.md` has a test or named evidence, cited as file:line in the report.
- Before and after screenshots of the output tab at both widths and themes that show the same page, and the capture counts for shown, hidden and closed.
- Touched suites green; `mix precommit` failures equal the base's (compare against 07ce45baad83becf8ea769d8ac89862e41eb204e with comm).
Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-df9.1/report.md: what changed, evidence, review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-df9.1 --path /Users/ryanmessner/dev/foreman/builds/fm-df9.1/report.md`. Then print SHARED-READER DONE alone on the last line.
