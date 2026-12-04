---
id: fm-w7e.1
title: "The status decision as one function, with saved screens"
type: task
status: closed
priority: 2
parent: fm-w7e
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 39; try-it and merge cards answered"
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The status decision as one pure function, proved by saved screens. Nothing on the board changes in this ticket.

- One function: input is the harness, the terminal title, the pane's current command, the screen text, the last agent report (state, counter, time) and the activity mark with its time. Output is the status (working, idle, waiting with a kind), the signal that decided (report, title, rule, activity) and the rule id.
- The signal order of decision 1: an agent report; a spinner glyph at the start of the title (Braille block or one of the four half-circle glyphs, then a space) gives working; a prompt rule that matches the live bottom of the screen gives waiting; a title that starts with the eight-spoked asterisk and a space with no rule match gives idle; all other cases use the activity mark with the 120 s quiet time. Title and rule signals apply only for harness claude while the current command is not a shell. A row with no harness uses the activity mark only.
- The prompt rules file (decision 2): for each rule an id, the state, the kind, the region (the last N non-empty lines, or the text after the last horizontal rule), and the patterns that must and must not match. First rules: tool permission dialog, Bash permission dialog, question with options, MCP input request, plan approval. The file records the Claude Code version each rule was checked against.
- Saved real screens (decision 9): for each rule at least one screen that must match and one that must not, for example the same dialog text quoted in a transcript. Capture them from real Claude Code panes.
- `foreman session explain --file <screen.txt> --title "<title>" --harness claude [--json]` runs the decision with no board and prints the status, the signal, the rule id and the lines of the region the rule read.

## Interfaces

Produces: the decision function and its result shape (status, kind, signal, rule id, matched lines), used by the monitor ticket and the status line ticket. Produces: the rules file and the saved-screen folder.

## Acceptance

- [ ] Each rule has a saved screen that matches and one that does not; all pass.
- [ ] A quoted dialog in the scrollback of an idle screen gives idle, not waiting.
- [ ] A title with a spinner glyph gives working even when the screen holds an old dialog above the live region.
- [ ] A shell as the current command gives the activity rule, whatever the title says.
- [ ] `foreman session explain --file` prints the same result as the function for three saved screens, and `--json` has the same fields.
- [ ] No tmux call and no database call in the function (it is pure).
