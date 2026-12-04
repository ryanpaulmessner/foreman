---
id: fm-2a4.2
title: "Snooze a card in Needs you until a set time"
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
close_reason: "Merged as PR 51; try-it and merge cards answered"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

The snooze table and the snooze machine (declared with `Foreman.Fsm`, one test per row of the spec's state table, with a fake clock). Build them for both subject types (card and session); this ticket uses the card type only.

On an open pending card in Needs you: a Snooze action with "1 hour", "Tonight" (19:00) and "Tomorrow" (09:00) in the board's time zone, each shown with its clock time; a choice less than 15 minutes away is not offered. After a snooze: the result line "Snoozed until <time>." with Undo for 10 s. A folded "Snoozed <n>" group at the end of Needs you, each row with the card title, "until <time>" and Wake. The empty text "Nothing needs you now. <n> snoozed." when the list is empty and some are snoozed.

A second form of the pending-cards query, "pending and not snoozed", used by the Needs you list, the inbox number (nav and page title), the request drawer, the notifications and the "Waiting on you" strip on Sessions. All other readers keep the full list: ticket, epic, initiative and This week pages show the card as pending with "snoozed until <time>", and the checks for work that waits without a card still count it. The asking session's row shows "Waiting on you" (soft) with "snoozed until <time>".

Wake: at its time (the board's tick), by Wake or Undo, or early when the agent replies on the card (`card-reply`) or updates it (`ask update`). One "Back from snooze: <question>" notification on both channels per wake, never again after a reload. A card that closes ends its snooze. On board start, load the open snoozes and wake each one whose time has passed. All card kinds can be snoozed. The asking agent sees no change. Covers decisions 5 and 7.

## Data (from the design pack)

```mermaid
erDiagram
  approval_requests ||--o{ snoozes : "card snooze"
  snoozes {
    bigint id PK "+ table"
    text subject_type "card or session"
    uuid subject_id
    timestamp until
    text state "snoozed, woke, ended"
    text woke_reason "time, by hand, early"
    timestamp woke_at
  }
```

## State (from the design pack)

```mermaid
stateDiagram-v2
  [*] --> snoozed: Ryan picks a time
  snoozed --> snoozed: Ryan picks another time
  snoozed --> woke: the time comes (time)
  snoozed --> woke: Ryan presses Wake or Undo (by hand)
  snoozed --> woke: card changed, or session waits on Ryan (early)
  snoozed --> ended: the card closes or the session ends
```

Rules to keep: a snoozed item is never counted and never notifies; it always comes back, at its time or early; waking shows it where it was with its real state; a board restart keeps every snooze and wakes the ones whose time passed.

## Acceptance

- [ ] Snooze a card for 1 hour: it leaves the list, the nav number and the page title drop by one, the request drawer does not list it, and no notification is sent for it. After the time (fake clock) it is back and counts again.
- [ ] The card still shows as pending with "snoozed until <time>" on its ticket page, and the waiting-without-card check does not flag its ticket.
- [ ] Undo within 10 s and Wake in the Snoozed group each bring it back at once.
- [ ] A card reply or an `ask update` from the agent wakes it at once.
- [ ] One "Back from snooze" notification on each channel per wake; a reload sends none again.
- [ ] A card answered or withdrawn while snoozed ends the snooze with no notification.
- [ ] A board restart keeps the snoozes; one whose time passed during the restart is awake after it.
- [ ] A choice less than 15 minutes away is not offered. A failed snooze shows "Not snoozed. Try again."
- [ ] The agent's `foreman wait` on a snoozed card stays pending and gets the answer as today.
- [ ] The migration is reversible and needs no backfill.
- [ ] `verify ui` of Needs you (snooze menu, result line, Snoozed group, empty with snoozed) at 1440 and 820, light and dark.
