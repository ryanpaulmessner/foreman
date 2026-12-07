---
id: fm-2a4.5
title: "Snooze a session until a set time"
type: task
status: closed
priority: 2
parent: fm-2a4
blocked_by: ["fm-2a4.2","fm-2a4.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-07
close_reason: "Merged in PR 72: snooze a session until a set time; try-it answered Works"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

The Snooze action (1 hour, Tonight, Tomorrow, as on a card) on a session row that is Working, Done or Idle, in the Tree and Grid views. It uses the snooze table and machine of the card-snooze ticket with the session subject type. A snoozed session shows only in a folded "Snoozed <n>" group under the tree (name, "until <time>", Wake), shows no "Done" mark, and is not counted in "Done <m>". It wakes at its time, by Wake, or early when it starts to wait on Ryan (a card, a permission prompt, a usage limit). A session that finished while snoozed is "Done" when it wakes. A session that ends closes its snooze. A session that waits on Ryan has no session Snooze action; he snoozes its card. Covers decision 6.

## State (from the design pack)

```mermaid
stateDiagram-v2
  w: Working
  i: Idle
  d: Done (not seen)
  q: Waiting on you
  s: Snoozed
  w --> s: you snooze it
  i --> s: you snooze it
  d --> s: you snooze it
  s --> q: the agent asks you (early wake)
  s --> w: the snooze time comes, or you press Wake (shows its real state)
```

Rule to keep: a session that waits on you is never hidden by a session snooze.

## Acceptance

- [ ] Snooze a Working, a Done and an Idle session: each leaves the tree and the Done count and shows in "Snoozed <n>" with its time.
- [ ] At the time (fake clock) or on Wake it is back in its place with its real state; one that finished while snoozed is "Done".
- [ ] A snoozed session that starts to wait on Ryan wakes at once and its card notifies as today.
- [ ] A session that waits on Ryan has no session Snooze action.
- [ ] A board restart keeps the session snoozes and wakes the ones whose time passed.
- [ ] The group and the action work in the Grid view. A failed snooze shows "Not snoozed. Try again."
- [ ] `verify ui` of the Sessions page (snooze menu, Snoozed group) at 1440 and 820, light and dark.
