---
id: fm-y8g.4
title: "Exit codes for ask and wait"
type: task
status: closed
priority: 2
parent: fm-y8g
blocked_by: ["fm-y8g.2","fm-y8g.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 46; try-it and merge cards answered"
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

Exit codes for the card commands and `wait` (spec decisions 6 and 7; Ryan chose "Yes, non-zero" on card ff75ac29).

- Group A commands and `wait` return the codes in the table of decision 6: 0 saved or queued (for `wait`: a final state); 2 usage; 3 out_of_order; 4 refused; 5 unknown; 6 not_saved; 7 token_missing or token_rejected; 8 too_large; 9 `wait` still pending at the timeout; 10 unavailable.
- `wait` for an id the board does not have keeps polling and says `not_found_yet` for the first 60 s of that `wait` call; after that it ends with exit 4.
- `wait --any`: 0 when one of the ids has a final state.
- Groups B and C keep their exit codes. The request id is printed for every `ask` result that has one.

## Interfaces

Consumes: all result kinds from tickets 1 to 3.

## Acceptance

- [ ] One CLI test per kind: a group A command returns the code in decision 6.
- [ ] `wait` on a declined card exits 0 and prints the state; `wait` that times out on a pending card exits 9.
- [ ] `wait <new id>` started before the spooled ask lands returns the pending card when it lands inside 60 s.
- [ ] `foreman report`, `foreman commit` and `foreman progress` on a board that does not answer: the exit code is the same as before (test).
- [ ] `foreman session register` with no board: `unavailable`, nothing in the spool, exit code as before.
- [ ] `ask` on a 409 answer exits 3 (today it exits 0).
