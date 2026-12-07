---
id: fm-2a4.6
title: "Notify Ryan when a coordinator finishes its turn"
type: task
status: closed
priority: 2
parent: fm-2a4
blocked_by: ["fm-2a4.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-07
close_reason: "Merged: a notification when a coordinator finishes its turn; try-it answered Works (the real macOS banner was not shown in a check)"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

When a session becomes "Done" and is still "Done" 5 s later, the board sends one notification: title "<session> finished", body "<project> · <ticket or kind>". It is sent for coordinators, and for a build only when its coordinator is not live. It goes out on the same two channels as card notifications, through a new session path beside the card path: the macOS notification (no click action, as today) and the browser notification, where a click opens the session page. One notification per finish: the key is the session and its finish time, so a reload or a board restart sends none again. `board.finish_notifications = false` turns it off; add the key to the board's config schema. A snoozed session sends none until it wakes; if it is "Done" when it wakes, the notification is sent then. Card notifications do not change. Covers decision 8.

## Flow (from the design pack)

```mermaid
sequenceDiagram
  participant P as Coordinator pane
  participant M as SessionMonitor
  participant L as Session lifecycle
  participant N as Notifications
  participant U as Ryan
  P->>P: the turn ends
  M->>P: read status and tmux clients (no focused client shows this pane)
  M->>L: Session: quiet, finished_at set
  Note over L: idle, finished_at later than seen_at: Done
  M->>N: after 5 s, still Done: "<session> finished"
  N-->>U: macOS and browser notification
```

## Acceptance

- [ ] With a fake sender: a coordinator that becomes Done sends one notification on each channel after 5 s; one that is seen within the 5 s sends none.
- [ ] A build with a live coordinator sends none; a build whose coordinator has ended sends one.
- [ ] A snoozed session sends none; when it wakes Done, it sends one.
- [ ] A reload and a board restart send none again for the same finish.
- [ ] `board.finish_notifications = false` sends none, and the config check accepts the key.
- [ ] A click on the browser notification opens the session page.
- [ ] Card notifications behave as before (their tests pass unchanged).
