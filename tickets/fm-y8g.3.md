---
id: fm-y8g.3
title: "Token and HTTP status results"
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
close_reason: "Merged as PR 44; try-it and merge cards answered"
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

Token and HTTP status results (the token rows of spec decision 1; ticket fm-ua3.16).

- No token path, or a token file that cannot be read: `token_missing`. The message names `FOREMAN_TOKEN_FILE`, never the path's content, and says if the write was queued.
- 401 or 403 from the board: `token_rejected`. 413: `too_large`. They keep today's spool behaviour; only the kind, the message and the hint change.
- A video the board cannot accept stays `refused` with the board's reason.

## Interfaces

Consumes: the result kinds from ticket 1. Produces: the kinds `token_missing`, `token_rejected`, `too_large`, used by ticket 4.

## Acceptance

- [ ] `env -i HOME=$HOME PATH=$PATH foreman show <id> --overlay --json` with the board up gives `token_missing`, and the message names `FOREMAN_TOKEN_FILE`. Baseline: "foreman unavailable; read was not queued".
- [ ] A write with no token and a working spool: `token_missing`, the message says "queued", and the request is in the spool.
- [ ] A fake board that answers 401: `token_rejected`. 413: `too_large`.
- [ ] Board down: the result is the same as in ticket 1 (`queued` or `not_saved`).
- [ ] A transport test for each case.
