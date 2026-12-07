---
id: fm-eww.4
title: "Resume from the banner"
type: task
status: closed
priority: 2
parent: fm-eww
blocked_by: ["fm-eww.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-07
close_reason: "Merged in PR 69 (775d035): Resume the checked sessions from the restart banner; try-it answered Works"
---

Spec: `docs/specs/session-recovery.md`. Design pack: `docs/specs/session-recovery.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

the button resumes the checked sessions one at a time, the main coordinator first, then coordinators, then builds; the next one starts when the one before left "starting", failed, or 60 s passed; a Pi build resumes on its stored model, pinned; a session that already runs is skipped; each row shows its result; a board restart in the middle continues with the rows that are left; a second tmux restart closes the batch as interrupted and offers a new one. Covers decisions 4, 5 and the rest of the state table.

## State (from the design pack)

```mermaid
stateDiagram-v2
  [*] --> offered: a tick finds a restart with live sessions
  offered --> resuming: Ryan presses Resume
  offered --> dismissed: Dismiss
  offered --> expired: 24 h pass
  resuming --> resuming: a row finishes, rows are left
  resuming --> done: the last row finishes
  done --> dismissed: Dismiss, or 24 h pass
  resuming --> interrupted: tmux restarts again (a new batch is offered)
  done --> interrupted: tmux restarts again (a new batch is offered)
```

Rules to keep: nothing starts before the press; an unchecked session never starts from the banner; a session starts at most one time from one batch; a session that already runs is skipped; a coordinator starts before its builds; a board restart in the middle starts nothing twice and loses no row; at most one batch is open.

## Acceptance

- [ ] Nothing starts before the button is pressed.
- [ ] Order: the main coordinator, then other coordinators, then builds; never two sessions "starting" at one time; the next starts when the one before left "starting", failed, or 60 s passed, and not less than 2 s after it.
- [ ] An unchecked session does not start. A session already live is "Skipped: already running".
- [ ] A Pi build runs on its stored model and Pi shows the model as pinned (the existing model-resume path is used, not changed).
- [ ] A failed coordinator does not stop its builds: they resume in their own window.
- [ ] The board restarts in the middle: the rows that are left resume, and no session has two panes. A row that was "starting" is not started again.
- [ ] A second tmux restart during or after a resume closes the batch as interrupted and offers a new one.
- [ ] The done line shows the counts, and Dismiss closes it.
- [ ] `verify ui` of the resuming and done states at 1440 and 820, light and dark.
