---
id: fm-y8g.1
title: "Named results in the delivery machine"
type: task
status: closed
priority: 2
parent: fm-y8g
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 40; try-it and merge cards answered"
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The CLI tells "not sent" from "sent, no answer", and every board command ends with one named result.

- The delivery machine's `unavailable` event becomes two events: `not_sent` (a connect failure or a missing token: no request bytes left the CLI) and `timed_out` (any failure after the request went out: a reply timeout, a closed connection, a 5xx answer).
- Result kinds from spec decision 1: `saved`, `refused`, `out_of_order`, `queued`, `unknown`, `not_saved`, `unavailable`, `usage`. In this ticket a timed-out write goes to the spool and ends `unknown` (spool ok or failed); the confirming state comes in the next ticket.
- Output shape from decision 2: `kind`, `message`, `hint`, and `request_id` for writes, in the JSON; `error:` and `hint:` lines on stderr without `--json`. The old `warning` key stays with the same text as `message`.
- Reads and the not-queued commands (decision 4, group C) end `unavailable` when no answer comes; nothing is queued.
- No exit code changes in this ticket.

## Interfaces

Produces: the result kind (an atom or string per decision 1) on every delivery result, used by tickets 2, 3 and 4. Produces: the events `not_sent` and `timed_out` on the delivery machine.

## State (from the design pack)

```mermaid
stateDiagram-v2
  [*] --> sending
  sending --> finished: accepted / saved
  sending --> finished: refused / refused
  sending --> finished: conflict / out_of_order
  sending --> spooling_not_reached: not_sent
  sending --> spooling_after_timeout: timed_out
  spooling_not_reached --> finished: spool ok / queued
  spooling_not_reached --> finished: spool failed / not_saved
  spooling_after_timeout --> finished: spool ok or failed / unknown
```

Rules to keep: R1 (`not_saved` only when no request reached the board and the spool write failed), R3 (a board refusal reaches the caller as `refused`), R4 (one request id per delivery).

## Acceptance

- [ ] Board down, Postgres up: `queued`. Board down, Postgres down: `not_saved`.
- [ ] A reply timeout never gives `not_saved`: it gives `unknown` with the hint `foreman wait <id>`.
- [ ] A 422 from the board gives `refused` with the board's reason and fields, as today.
- [ ] A 5xx answer counts as timed out, not as not sent.
- [ ] `foreman show --overlay` with no board: `unavailable`, nothing in the spool.
- [ ] JSON has `kind`, `message`, `hint`; the `warning` key is still there. Without `--json`, stderr has `error:` and `hint:`.
- [ ] Exit codes are the same as before this ticket for every command (test).
- [ ] The generated machine doc in `docs/machines/` is regenerated.
- [ ] One transport test per row of the table above, with a fake board and a fake spool.
