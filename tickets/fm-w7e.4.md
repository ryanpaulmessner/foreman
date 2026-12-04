---
id: fm-w7e.4
title: "The status line says which signal decided, and foreman session explain"
type: task
status: closed
priority: 2
parent: fm-w7e
blocked_by: ["fm-w7e.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 61 (fe9f730); try-it answered Works 2026-12-04"
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The status line says which signal decided, and `foreman session explain <name>` (decision 8 and the UI states). Mockup: https://claude.ai/artifact/2zKujHQoZCm5LhRVi4BKXK.

- The status line on the session detail page and on the Sessions tree rows (the shared badge component) gets the signal as its last part. Copy per state:
  - Prompt rule matched: "<prompt name> · <time> ago · seen on screen"
  - Terminal title, working: "[Round N ·] for <time> · terminal title"
  - Terminal title, idle: "for <time> · terminal title"
  - Report from the agent: "<detail> · reported by the agent"
  - Activity rule: "output <time> ago · activity rule"
  - The pane could not be read: "Status from <time>. The board cannot read this pane now."
  - Dead session: no evidence part, as today.
- For a card the board made from the screen, the next-step panel says "It shows a permission dialog." (or "It asks a question with options."), then "Answer it in the terminal. The board does not type this answer.", with one button: Focus terminal (terminal icon).
- The Idle badge gets the neutral fill; today it has none.
- `foreman session explain <name> [--json]` for a live session: the status, the signal, the rule id, the title and the lines of the region the rule read.

## Interfaces

Consumes: the stored signal and rule id (ticket 2), the rule-made card facts (ticket 3), the decision function's explain output (ticket 1).

## Acceptance

- [ ] One LiveView test per state in the list above, with its copy.
- [ ] The next-step panel for a rule-made card has the copy above and the Focus terminal button; a hook-made card is unchanged.
- [ ] `foreman session explain <name>` on a live session names the signal and, for a rule, prints the lines it matched.
- [ ] `verify ui` screenshots of the session detail page and the Sessions page at 1440 and 820, light and dark, before and after.
- [ ] At 820 the status stays first when the line wraps.
