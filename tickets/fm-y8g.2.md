---
id: fm-y8g.2
title: "Confirm a slow ask with the same request id"
type: task
status: closed
priority: 2
parent: fm-y8g
blocked_by: ["fm-y8g.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 43; try-it and merge cards answered"
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

For the card commands, a reply timeout is confirmed with the same request id (spec decisions 3, 4 and 5).

- Group A commands: `ask` (all kinds but `session_waiting`), `ask update`, `withdraw`, `card-reply`, `answer`, `epic` events.
- On `timed_out`, a group A delivery enters a new `confirming` state: the CLI sends the same request with the same request id again until it gets an answer or a 40 s total budget ends. It never makes a new request id.
- When the budget ends, the CLI writes the request to the spool and ends `unknown`, with the hint `foreman wait <id>`.
- Group B (stage events, `attach`, `detach`) keep the 2 s reply limit and are not confirmed.

## Interfaces

Consumes: the events and result kinds from ticket 1. Produces: the `confirming` state and the `budget_ended` event.

## State (from the design pack)

```mermaid
stateDiagram-v2
  sending --> confirming: timed_out (group A)
  confirming --> finished: accepted / saved
  confirming --> finished: refused / refused
  confirming --> finished: conflict / out_of_order
  confirming --> spooling_after_timeout: budget_ended
  spooling_after_timeout --> finished: spool ok or failed / unknown
```

Rules to keep: R2 (after a reply timeout the reply is never `not_saved`), R4 (one request id), R5 (every delivery finishes within its budget). The board keeps no receipt for a 404 or 503 answer; a resend of those runs the command again, which changes nothing.

## Acceptance

- [ ] A fake board that answers an ask after 5 s: the CLI prints the request id and ends `saved`. The fake board ran the command one time.
- [ ] A fake board that saves and never answers: `unknown` after about 40 s, the request is in the spool, and the request id is the same in every send.
- [ ] A refusal that arrives on the second send reaches the caller as `refused` with its reason.
- [ ] `ask review_ui` with a 6 MB video against a scratch board on a loaded machine: the card exists and the result is `saved` or `unknown`, never `not_saved`.
- [ ] `foreman progress` on a slow board still returns within the old limit.
- [ ] A test proves no delivery runs longer than its budget.
