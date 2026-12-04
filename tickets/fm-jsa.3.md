---
id: fm-jsa.3
title: "The queue holds every message kind and reports the result"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: ["fm-jsa.2","fm-w7e.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 54; try-it and merge cards answered"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The queue holds every message kind and reports the result (decisions 1, 2, 4, 5, 6). Needs the session status work: `fm-w7e.2` must be done first.

- Table: the unique index on the card id becomes a plain index (a card can have several messages over time); new columns for the sender and the hold time; new kinds (card question, message, note to all, CLI send); the target can be any live session.
- Machine: today's states queued, sending, sent, failed, withdrawn become the states of the spec's table: waiting, typing, entered, sent and started, sent but not started, not entered, expired, cancelled, session ended, failed while typing. Regenerate the machine doc.
- A message is claimed only when the target session is idle or waits on a question in chat, and no other message is being typed into that pane; the typing function does the last check.
- After Enter the machine watches the target: working within 10 s gives "sent, started"; otherwise "sent, not started".
- Hold times per kind as in decision 4. Answer notes and relaunch notes keep today's rules: they wait while their coordinator is ended and are typed when it resumes.

## Interfaces

Consumes: the typing function (ticket 2); the session status and the `output_changed` event of the target (fm-w7e.2). Produces: `enqueue(target, sender, kind, text, hold)` and the message end states, used by the card, session page, note-to-all and CLI tickets.

## Data (from the design pack)

```mermaid
erDiagram
  queued_notes {
    text kind "~ + card_question, message, note_to_all, cli_send"
    text state "~ + entered, not_entered, expired, session_ended, sent_not_started"
    uuid coordinator_id "~ the target: any live session"
    uuid request_id "~ unique index removed"
    uuid sender_id "+ the session that sent it (null for Ryan)"
    timestamp hold_until "+ when a waiting message expires (null = no limit)"
  }
```

## State (from the design pack)

```mermaid
stateDiagram-v2
  [*] --> waiting
  waiting --> typing: the prompt is empty and the agent is idle
  typing --> waiting: the box is not empty at the last check (no key typed)
  typing --> entered: the box holds exactly our text, Enter
  typing --> not_entered: other text in the box, or not readable
  typing --> failed_while_typing: tmux error, or no result for 60 s
  entered --> sent_started: the agent starts within 10 s
  entered --> sent_not_started: 10 s pass
  waiting --> expired: the hold time ends
  waiting --> cancelled: cancel, or the card is answered
  waiting --> session_ended: the session ends
```

## Rules to keep (from the spec's state table)

- A text is typed at most one time.
- No key is typed without a check, just before it, that the prompt box is empty and the agent is idle.
- Enter is pressed only when the box holds exactly the text the board typed, and the agent is idle.
- When other typing is in the box, no Enter is pressed.
- Two messages are never typed into one pane at the same time.
- A message that was not typed can always be cancelled.
- A board restart does not lose a waiting message and does not type one twice.

## Acceptance

- [ ] One test per row of the state table and per kind in the hold table, with a fake tmux and a fake clock.
- [ ] A board restart with a waiting message: it is typed one time after the restart. A restart during typing: the message ends "failed while typing" and is not typed again.
- [ ] A second message for a card that already has one, and a message for a card that has an answer note, are both accepted.
- [ ] Existing answer notes and relaunch notes behave as before (their tests pass).
- [ ] The migration is reversible while no card has two rows.
