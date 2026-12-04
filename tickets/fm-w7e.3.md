---
id: fm-w7e.3
title: "A card for a prompt the board sees on screen"
type: task
status: closed
priority: 2
parent: fm-w7e
blocked_by: ["fm-w7e.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 56; try-it and merge cards answered"
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

A card for a prompt the board sees on screen (decision 4; Ryan chose "Make a card" on card 1a75283c).

- When a prompt rule gives waiting and the session has no open card, make a session-waiting card with the reason the hooks use: `permission` for a permission dialog, `input` for a question with options.
- The card stores the pane, the pane's process and the id of the rule that matched. It closes when that rule has not matched for two reads in a row. It does not use the whole-screen digest, and the existing external-card reconcile skips these cards.
- The card has a Focus terminal action and no answer box.
- No card for a session on the board's own tmux server (the hook's card is the only one). No card for a session row with no project and ticket; that session still shows "Waiting on you" on the Sessions pages.

## Interfaces

Consumes: the waiting signal and rule id from ticket 2. Produces: session-waiting cards whose facts carry the rule id (used by the status line ticket for the next-step panel).

## Flow (from the design pack)

```mermaid
sequenceDiagram
  participant P as Claude pane
  participant M as SessionMonitor
  participant R as Requests
  participant U as Ryan
  P->>P: Bash permission dialog
  M->>P: list panes, capture
  M->>R: open session-waiting card (pane, pid, rule id)
  R-->>U: card in Needs you, notification
  U->>P: answers in the terminal
  M->>P: two reads without the rule match
  M->>R: close the card
```

## Acceptance

- [ ] A Claude session started by hand in tmux and registered (no hooks) with a ticket: a Bash permission dialog makes one card within 5 s; answering in the terminal closes it within 10 s.
- [ ] A redraw under the dialog does not close the card and does not make a second one.
- [ ] A board-launched session with the same dialog gets only the hook's card.
- [ ] A registered session with no project and ticket gets no card and shows "Waiting on you".
- [ ] The card has Focus terminal and no answer box (LiveView test).
