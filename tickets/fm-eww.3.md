---
id: fm-eww.3
title: "Detect a restart and show the banner"
type: task
status: closed
priority: 2
parent: fm-eww
blocked_by: ["fm-eww.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged in PR 63 (0f13aff); try-it answered Works"
---

Spec: `docs/specs/session-recovery.md`. Design pack: `docs/specs/session-recovery.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

the board remembers each tmux server's start time; a new server, or no server with two or more sessions ending together, gives those sessions the reason "restart" and makes one batch; the Sessions page shows the banner with the list, the default checks (not checked: idle for more than 24 h, paid model; no checkbox: cannot resume, with the reason), and Dismiss. The batch closes after 24 h. The Resume button is there but off until ticket 5. Covers decisions 2, 3 and the offered, dismissed and expired rows of the state table.

## Data (from the design pack)

```mermaid
erDiagram
  restart_batches ||--o{ restart_batch_rows : has
  restart_batches {
    text state "offered, resuming, done, dismissed, expired, interrupted"
    timestamp restarted_at
    text tmux_socket
  }
  restart_batch_rows {
    uuid session_id
    boolean checked
    text result "waiting, starting, resumed, not_resumed, unconfirmed, skipped"
    text reason
  }
```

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

- [ ] With a fake tmux runner: a new server start time ends every live row on that socket with reason restart, also a row whose old pane id is listed again.
- [ ] No server and two or more live sessions: restart and one batch. No server and one live session: "pane gone", no batch. A tmux error: nothing ends, no batch.
- [ ] The banner shows one row per session with name, kind, agent and model, ticket and what it was doing; default checks follow the spec (idle over 24 h and paid model are not checked; cannot resume has no checkbox and shows the board's existing reason text).
- [ ] Dismiss closes the banner; the sessions keep their own Resume button. An unused batch closes after 24 h (fake clock).
- [ ] A second restart while a batch is offered adds its sessions to that batch. At most one batch is open.
- [ ] The batch and its rows are stored: a board restart shows the same banner with the same checks.
- [ ] `verify ui` of the banner (offered, nothing can resume, nothing checked) at 1440 and 820, light and dark.
