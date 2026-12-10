You are a build session in foreman (/Users/ryanmessner/dev/foreman-worktrees/mermaid-upgrade, branch fm-ys4-mermaid-upgrade, base 3deef75adf2c1ebd2e5cd3f33007a290d4c56614). A coordinator session dispatched you and will read your output. Work autonomously; ask only when a decision is genuinely the user's.

## Goal
The board draws Mermaid diagrams with Mermaid 12.4.1 and a theme that matches the board, so arrows run on grid lines with rounded corners and a diagram can no longer freeze the browser tab. Today the board vendors Mermaid 11.4.1: its arrows are loose curves, and an `erDiagram` attribute comment that holds a `~` makes `mermaid.render` never return, which froze Ryan's Firefox tab on 2026-12-10 (ticket fm-ys4).

## Read first
- `AGENTS.md`, then `assets/js/mermaid.js`, `assets/vendor/mermaid.README.md`, and where the Mermaid hook is used in `lib/foreman_web` (documents, epic design pack, the document drawer on a Needs you card).
- `/Users/ryanmessner/dev/foreman/tickets/fm-ys4.md`.
- The author-side checker `/Users/ryanmessner/dev/utils/skills/skills/design-pack/scripts/check-mermaid.cjs` (read only). It reads the Mermaid version from the line "`mermaid.min.js` is Mermaid **x.y.z**" in `assets/vendor/mermaid.README.md` and turns the file's last `export default <name>;` into a global. Keep both of those shapes.
- The coordinator's trial, for reference only: `/private/tmp/claude-504/s/942764366887/scratchpad/mm-trial/` (`trial.cjs`, `out-*.png`). It may be gone after a restart; do not depend on it.

## Tickets
fm-ys4, ticket files (`tickets/`). The coordinator has set it in progress and owns ticket creation and closure.

## Skills
- `tdd` at these seams: the existing tests that cover the Mermaid hook and the Markdown rendering of a mermaid block, plus one headless browser check you add under `tools/` or the existing acceptance pattern that draws a diagram on a real page.
- `verify-before-claiming` before writing the report.
- `code-review` on your own diff against 3deef75adf2c1ebd2e5cd3f33007a290d4c56614 before printing the marker: Standards and Spec axes (Spec = fm-ys4 and this brief), plus Risk because a vendored library changes. Run the axes one after another in this session; spawn no subagents. Fix every Critical and Important finding, then re-run the gate.

## Decisions already made
1. Ryan approved the upgrade and the download in chat on 2026-12-10 ("let's upgrade whatever we need to to get those to render better"). Download exactly one file: `https://cdn.jsdelivr.net/npm/mermaid@12.4.1/dist/mermaid.min.js` (5,757,583 bytes when the coordinator fetched it). Record version, URL, byte size, sha256 and this approval in `assets/vendor/mermaid.README.md`, in the same form as today. Download nothing else and add no npm package.
2. No ELK layout add-on. The coordinator's trial showed that Mermaid 12.4.1 with its default layout already draws right-angle arrows with rounded corners for state, data and sequence diagrams; ELK gave no visible gain and costs 2.3 MB.
3. Theme: use Mermaid's `base` theme with theme variables taken from the board's own design tokens (font, text, border, line, surface colors), one set for light and one for dark. Read the token values from the page at draw time or from the CSS the board already ships; do not hard-code a second palette if the tokens can be read. The diagram must follow the theme switch as today.
4. Keep the safety settings of the hook: `securityLevel: "strict"`, `htmlLabels: false`, the DOMPurify forbid list, the `secure` list, the queue, and the "Cannot draw diagram. Check the source." fallback with the source text.
5. Add a guard so one diagram cannot hold the page: if the upgrade alone does not make every block in the test set return, say so in the report and propose the smallest guard; do not build a worker or iframe design without the coordinator.
6. Wide diagrams keep their own horizontal scroll; the page body must not scroll sideways.

## Rules
- Work only in this worktree, except the report path below in ~/dev/foreman/builds/ (write only that folder there). Never run mix in ~/dev/foreman (the live board runs there with a code reloader). Do not touch other worktrees, ~/dev/utils/skills, ~/.config/foreman (read-only is fine), ~/.local/bin/foreman, ~/.pi/agent or ~/.claude.
- No commits, pushes, merges. Do not edit `docs/specs/*` or `docs/machines/*`. Do not restart the board or touch its database (`foreman_dev`). No real board asks from tests or a preview.
- tmux: no command against the default server or `-L foreman` / `-L board` except read-only `list-panes`. Never send keys to, capture from, or kill a pane there: those are Ryan's live sessions. Use your own scratch server (`tmux -L mermaid-upgrade-scratch`) if you need one, and kill only that server when you are done.
- **Stop only processes you started, by PID.** Never `pkill`, `killall` or a kill by name or pattern.
- **Browser checks are headless only.** Never open a visible browser window. Never send a real macOS notification.
- Never run `mix hex.repo list` or `mix hex.config`, `pgrep -fl` or `ps -E`.
- Tests: `MIX_TEST_PARTITION=mermaid-upgrade`, `TMPDIR=/private/tmp/mermaid-upgrade/` (make it; a path with no symlink), `FOREMAN_URL=http://127.0.0.1:9`, and remove `~/.pi/agent/shims` from PATH: `export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '.pi/agent/shims' | paste -sd: -)`. Use `mix test --max-cases 4`. `deps/` was copied from main; run `MIX_ENV=test mix ecto.create` and `MIX_ENV=test mix ecto.migrate` first. Check that `elixir -e 'IO.puts :erlang.system_info(:otp_release)'` prints 27.
- The base has 27 known test failures. Before you change code, run the full suite one time and save the list of failing tests; at the end compare yours with `comm`. CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest can flake; re-run them alone before you count them. The Mac is under load (load average about 10); a slow run is not a failure.
- SSH to GitHub hangs on this Mac today. Do not run `git fetch`, `git pull` or any command that needs the remote.
- No inline `<script>` tags, no new JavaScript package setup. No harness dirs.
- On-screen text and docs: plain words, simplified technical English.

## Browser checks
foreman is not registered with devserve. For screenshots and the try-it, start this worktree's server on `PORT=4838` against a scratch dev database (`foreman_mermaid_preview`, never the board's), its own `FOREMAN_CONFIG_DIR` in /private/tmp with a config that lists this worktree as a repo so its documents show, a scratch tmux server set as both sockets, and stub `claude` and `pi` first on PATH. Make one test document in the preview's repo (not in this worktree's `docs/specs/`) that holds: a data diagram with a `~` in an attribute comment, a state diagram with grouped states and about 20 arrows, a sequence diagram with an `alt` block, a flowchart, and one block with a syntax error. Take screenshots with the `verify` skill (`verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`) of the Documents page showing that file, a machine doc page (`stage`), and an epic page with a design pack, at 1440x900, 820x1180 and 390x844, light and dark, before (the base) and after. Look at each image. Use the `walkthrough` skill to write `/Users/ryanmessner/dev/foreman/builds/fm-ys4/walkthrough.json` (a short one: open the test document, see each diagram, switch the theme, open the stage machine doc) and run `walkthrough record` against the preview. Leave the preview running and give its PIDs.

## Build loop
Use the `foreman` skill's best-effort sender for `foreman progress fm-ys4 "<milestone; next step>"` at milestones; warnings never block work. For a question you cannot answer, run `foreman ask decision fm-ys4 --question … --text $'What: …\nPart of: one-off bug fm-ys4\nFrom: the mermaid-upgrade build\nWhy now: …' --option … --option-detail … --recommendation …` directly, then `foreman wait <id> --timeout 7200`; resume only with `state: answered`.

## Done when
- `assets/vendor/mermaid.min.js` is Mermaid 12.4.1 and the README records it; the app bundle builds; the page weight change is stated in the report.
- `node /Users/ryanmessner/dev/utils/skills/skills/design-pack/scripts/check-mermaid.cjs --mermaid <this worktree>/assets/vendor/mermaid.min.js <files>` reports the new version and 0 bad for: every file in `docs/machines/`, every `docs/specs/*.design.md`, and your test document without its syntax-error block. The `~` data diagram returns in under 5 seconds.
- In the preview, each diagram of the test document draws in both themes with right-angle, rounded arrows; the syntax-error block shows "Cannot draw diagram. Check the source." with its source; the theme switch redraws; nothing in the browser console is an error; the body does not scroll sideways at any of the three widths.
- The full suite has no new failure against your saved base list; formatting is clean for the files you changed (do not run a bare `mix format`).
- Work until every item above holds. Hand off early only near your context limit, at a clean, green point, with a precise list of what remains.

## Report back
Write /Users/ryanmessner/dev/foreman/builds/fm-ys4/report.md: what changed, evidence (checker output, screenshot paths before and after), a `## Try it` block (URL, PIDs with start times, database, seed command, walkthrough path, record result, video path), review findings per axis with what you fixed and what you left open, anything else open, final gate output. Use the `foreman` skill's best-effort sender for `foreman report fm-ys4 --path /Users/ryanmessner/dev/foreman/builds/fm-ys4/report.md`. Then print MERMAID-UPGRADE DONE alone on the last line.
