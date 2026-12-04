---
id: fm-w7e.5
title: "The board takes status reports from an agent"
type: task
status: closed
priority: 2
parent: fm-w7e
blocked_by: ["fm-w7e.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 53; try-it and merge cards answered"
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The board takes status reports from an agent (the board half of decision 5).

- A new command: `foreman session report --state working|idle|waiting [--kind question|permission|usage_limit] --seq <n>`. It finds the session by its registered name (`FOREMAN_SESSION`), so it works for a build in its own window and for a build in a pane of its coordinator's window.
- The board stores the reported state, the counter and the time on the session row and ignores a report with a counter lower than the last one for that session.
- A report is signal 1 in the decision: it is used until the pane's title or activity mark changes after the report's time and gives a different answer two reads in a row.
- A waiting report makes the same card as today's `ask session_waiting` for that reason; a later working or idle report closes it.
- The command is not queued when the board is down (it belongs to the not-queued group of the CLI spec).

## Interfaces

Produces: the `foreman session report` command, used by the Pi extension ticket in the skills repo. Consumes: the report columns and the decision function.

## Flow (from the design pack)

```mermaid
sequenceDiagram
  participant Pi as Pi build
  participant C as foreman CLI
  participant B as Board
  Pi->>C: session report --state waiting --kind permission --seq 42
  C->>B: report
  B->>B: Session: permission_prompt, card opens
  Pi->>C: session report --state working --seq 43
  B->>B: card closes, Session: prompt_cleared
  Note over B: a report with seq 40 that arrives now is ignored
```

## Acceptance

- [ ] A report for a build registered in a pane of its coordinator's window reaches the right session row.
- [ ] A lower counter is ignored; an equal counter is ignored.
- [ ] A waiting report opens one card; the next working report closes it and the session shows Working.
- [ ] An idle report marks the session Idle at once (no two-read wait for a report).
- [ ] With the board down the command returns fast and nothing is in the spool.
- [ ] `foreman help session` lists the command if the help table exists at that time.
