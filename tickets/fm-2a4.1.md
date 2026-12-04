---
id: fm-2a4.1
title: "Pins: keep chosen sessions in a Pinned group on the Sessions page"
type: task
status: closed
priority: 2
parent: fm-2a4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged as PR 50; try-it and merge cards answered"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

A pin button on a session row, shown on hover and focus (and in the row's menu button for touch), in the Tree view and in the Grid view. Pinned sessions show in a "Pinned" group above the strip, in the order they were pinned, with their normal badge; they also stay in the tree. The pin is stored on the board. A pin lasts until Ryan removes it or the session has been ended for 7 days. A pinned session that has ended stays in the Pinned group; it shows in the tree only when "Show ended" is on. Covers decision 4.

## Data (from the design pack)

```mermaid
erDiagram
  agent_sessions {
    timestamp pinned_at "+ null = not pinned; the pin order"
  }
```

## Acceptance

- [ ] Pin a session: it shows in "Pinned" and in the tree; a reload and a board restart keep the pin; Unpin removes it.
- [ ] Two pins show in the order they were pinned.
- [ ] With no pins the group is not shown.
- [ ] A pinned session that ended stays in "Pinned"; 7 days after its end (fake clock) the pin is gone.
- [ ] The pin button and the group work in the Grid view, and with the keyboard (focus shows the button; it has an accessible name and a tooltip).
- [ ] The row height does not change on hover.
- [ ] The migration is reversible and needs no backfill.
- [ ] `verify ui` of the Sessions page (Tree and Grid; pins, no pins) at 1440 and 820, light and dark, before and after.
