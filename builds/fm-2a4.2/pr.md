## Summary

Second ticket of the epic "sessions attention": snooze a pending card in Needs you.

```mermaid
stateDiagram-v2
  [*] --> snoozed: Ryan picks 1 hour, Tonight 19:00 or Tomorrow 09:00
  snoozed --> snoozed: Ryan picks another time
  snoozed --> woke: the time comes
  snoozed --> woke: Wake or Undo
  snoozed --> woke: the agent replies on the card or updates it
  snoozed --> ended: the card closes
```

- New table `snoozes` (one open snooze per card or session; session snooze is a later ticket).
- `Requests.pending_visible/0` leaves snoozed cards out for: the Needs you list, the count in the nav and the page title, the request drawer, the notifications, the Sessions strip. All other readers keep the full list and show "snoozed until <time>". The agent's `wait` and its JSON do not change.
- One "Back from snooze" notification per wake on each channel, kept over a restart.

## Evidence

- **Before:** a card Ryan cannot act on yet stays in the list.
  **After:** 71 touched tests pass (one per row of the state table, every reader, wake paths, two browser tabs, all eight card kinds, the CLI wait on a snoozed card). Full suite: 1885 tests, the same 27 failures as the base (`builds/fm-2a4.2/report-r2.md`).
- 24 screenshots at 1440 and 820, light and dark; the coordinator looked at them. Ryan answered the try-it card "Works" on 2026-12-03.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

New table only; no change to `approval_requests`. Run the migration before the new code serves. Accepted limit: a board crash between marking a wake notification as sent and sending it loses that one notification.
