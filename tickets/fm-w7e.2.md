---
id: fm-w7e.2
title: "The monitor uses the status decision for Claude sessions"
type: task
status: closed
priority: 2
parent: fm-w7e
blocked_by: ["fm-w7e.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 49; try-it and merge cards answered"
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The monitor uses the decision function for Claude sessions (decisions 1, 3, 6, 7).

- Add the pane title and the pane's current command to both listings the monitor makes each tick: the default tmux server's pane listing and the board server's window listing.
- Capture a pane's screen for the prompt rules only when the title did not say working and the title or the activity mark changed since the last capture.
- Idle needs two reads in a row; working and waiting apply on the first read.
- Fire the lifecycle events from the signals: working gives `output_changed`; idle on two reads gives `quiet`; waiting with kind permission gives `permission_prompt`; kind question gives `asked`; a prompt that has not matched for two reads gives `prompt_cleared` or `last_card_closed`. These fire also for a session with no card. The machine itself does not change.
- Five new nullable columns on the session row: the last reported state, its counter and its time; the signal and the rule id that decided the current status. The migration is reversible and needs no backfill.
- Write a session row only when its status or its evidence changes. Remove the "output N ago" text where the status no longer comes from the activity rule.
- A tmux error changes nothing and keeps the last status; a missing pane ends the session, as today.

## Interfaces

Consumes: the decision function from ticket 1. Produces: the stored signal and rule id per session (used by the status line ticket), and the lifecycle events fired from signals (used by the card ticket).

## Data (from the design pack)

```mermaid
erDiagram
  agent_sessions {
    text report_state "+ last state the agent reported"
    bigint report_seq "+ counter of that report"
    timestamp report_at "+ time of that report"
    text status_signal "+ report, title, rule or activity"
    text status_rule "+ id of the prompt rule that matched"
  }
```

## Rules to keep (from the spec's state table)

- A session that waits on you never shows as working or idle while its prompt is on screen.
- A session with an open card shows "Waiting on you".
- Old output never makes a session wait.
- A session the board cannot read keeps its last status.

## Acceptance

- [ ] With a fake tmux runner: a title that changes from spinner to idle gives `quiet` on the second read, not the first.
- [ ] A prompt rule match on a session with no card moves it to waiting; two reads without the match move it back.
- [ ] 10 working sessions over 100 ticks with no status change: no session row update (count the writes).
- [ ] No screen capture for a session whose title says working; no capture when neither title nor mark changed.
- [ ] A program that is neither Claude nor Pi behaves as before (activity rule, 120 s).
- [ ] The lifecycle machine's own tests pass with no change to the machine.
- [ ] On a real board in the worktree: a Claude session that ends a turn shows Idle within 10 s, and one that starts a turn shows Working within 5 s.
