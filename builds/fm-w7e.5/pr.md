## Summary

A ticket of the epic "session status you can trust": the board takes status reports from an agent.

```text
foreman session report --state working|idle|waiting [--kind question|permission|usage_limit] --seq <n> [--started-at <time>]
  finds the session by its registered name (FOREMAN_SESSION)
  board: stores state, counter and time on the session row
         ignores a counter that is not higher (a later --started-at lets a restarted agent begin again)
         fires the existing lifecycle events; the report is signal 1 of the status decision
         waiting  -> opens the same card as a hook's session-waiting card (one card per waiting session)
         working or idle -> closes that card
  no board answer: unavailable, one attempt, nothing queued
```

One nullable column `report_started_at`. The lifecycle machine does not change. This branch merged `main` once (one conflict, in the session-waiting module) and then added the command to the help table.

## Evidence

- **Before:** only sessions with Claude hooks can tell the board they wait; a Pi build cannot.
  **After:** 108 touched tests pass on the merged branch (counters, restart, each waiting kind opens and closes one card, a build in a pane of its coordinator's window reaches its own row, help forms, no spool write). Full suite: the same 27 failures as the base (`builds/fm-w7e.5/report.md`, `report-r2.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Run the migration before the new code serves. Nothing sends reports yet: the Pi extension that does is a ticket in the skills repo.
