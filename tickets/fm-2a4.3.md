---
id: fm-2a4.3
title: "The board knows which sessions Ryan has seen (terminal focus and the output tab)"
type: task
status: closed
priority: 2
parent: fm-2a4
blocked_by: ["fm-w7e.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged in PR 62 (17c9008) with fm-2a4.4"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

One pure function that decides "seen" for a session. Input: the session's pane, the tmux clients (active pane of the active window, focus, last activity) and the board page signal. Output: seen or not. It is tested without tmux.

The monitor reads the clients of both tmux servers (the default one and `-L foreman`) on each tick; today it reads no client focus. Terminal rule: the pane is the active pane of the active window of a client that has focus, on two ticks in a row. If tmux gives no focus fact for a client, the client's last activity within 10 s is used.

The session page reports focus as well as visibility. Board rule: the detail page is open with the Recent output tab shown, in a browser tab that is visible and has focus, for 2 s.

The seen time is stored on the session row. Nothing shows on a page in this ticket. Covers decision 2.

## Data (from the design pack)

```mermaid
erDiagram
  agent_sessions {
    timestamp seen_at "+ last time Ryan saw it"
  }
```

## Acceptance

- [ ] The pure function: one test per rule (active pane in a focused client on two ticks; one tick only is not seen; a client with no focus fact and activity within 10 s; a client with no focus fact and older activity is not seen; the board signal).
- [ ] With a fake tmux runner, the monitor sets the seen time for the pane in front of a focused client on the second tick, on each of the two servers, and for no other pane.
- [ ] The session page with the output tab shown in a focused, visible browser tab sets the seen time after 2 s; a background tab, or another tab of the page, does not.
- [ ] The extra tmux read is one command per server per tick, not one per session.
- [ ] A tmux error leaves every seen time as it was.
- [ ] The migration is reversible and needs no backfill.
