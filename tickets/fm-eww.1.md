---
id: fm-eww.1
title: "Store why a session ended and what it was doing"
type: task
status: closed
priority: 2
parent: fm-eww
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 42; try-it and merge cards answered"
---

Spec: `docs/specs/session-recovery.md`. Design pack: `docs/specs/session-recovery.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

the end reason (stopped, parked, exited, pane gone, restart) and the state just before the end on the session row; the ended page's header uses the reason ("Ended 5 min ago. The pane closed."). In this ticket "restart" is not detected yet: a vanished pane gets "pane gone". Covers decisions 1 and 9.

## Data (from the design pack)

```mermaid
erDiagram
  agent_sessions {
    text end_reason "+ stopped, parked, exited, pane_gone, restart"
    text ended_from "+ the state just before it ended"
  }
```

## Acceptance

- [ ] Stop, park, a pane closed by hand and an agent exit each store their own end reason, and the state just before the end is kept.
- [ ] The ended page's header shows the copy of spec decision 9 for each reason; a row with no reason (ended before this ticket) shows today's text.
- [ ] The migration is reversible and needs no backfill.
- [ ] `verify ui` of an ended session page at 1440 and 820, light and dark, before and after.
