# Design pack: A CLI that tells the truth

Spec: `docs/specs/cli-truth.md` · Drawn at: foreman `6767115` · Legend: green = added, amber = changed, red = removed

## Data

Skipped: the spec changes no table or column. The receipt table (`agent_receipts`) and the spool table (`spooled_events`) are read and written as today.

## State

### Delivery machine: now

from: the `transition` lines of `Foreman.DeliveryMachine` (`lib/foreman/delivery_machine.ex`), at `6767115`. Replies are mapped to text in `Foreman.CLITransport.advance/5`.

```mermaid
stateDiagram-v2
  [*] --> sending
  sending --> finished: accepted / reply ok
  sending --> finished: conflict / reply conflict (exit 3)
  sending --> finished: refused / reply warning
  sending --> spooling: unavailable / persist request
  spooling --> finished: saved / reply "spooled"
  spooling --> finished: failed / reply "not saved"
```

Today one event, `unavailable`, covers four different facts: no token, no connection, a reply that came too late, and an HTTP status the CLI does not know (401, 403, 413, 5xx). All four go to the spool, and a failed spool write prints "not saved" for all four.

### Delivery machine: proposed

Model-checked with TLC. Report page: https://claude.ai/artifact/7amPHiyWqeRxh5c7WoSKvF. Model files: `Delivery.tla`, `Delivery.cfg`, `view.ts` in the coordinator's scratch folder `sc-cli-truth`; rerun with `~/.agents/skills/statechart/scripts/statechart Delivery.tla --config Delivery.cfg --view view.ts --out out2`.

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  classDef changed fill:#fdf0c8,stroke:#b8860b,color:#123
  [*] --> s0
  s0: Sending
  s1: Spooling, board not reached
  s5: Confirming (same request id)
  s6: Spooling after a timeout
  s2: Finished saved
  s3: Finished out_of_order
  s4: Finished refused
  s7: Finished not_saved
  s8: Finished queued
  s9: Finished unknown
  s0 --> s2: the board answers
  s0 --> s3: the board answers
  s0 --> s4: the board answers
  s0 --> s1: no connection or no token
  s0 --> s5: no reply in time (ask and other confirmed commands)
  s0 --> s6: no reply in time (best-effort commands)
  s5 --> s2: the board answers
  s5 --> s3: the board answers
  s5 --> s4: the board answers
  s5 --> s6: the time budget ends
  s1 --> s8: the spool write works
  s1 --> s7: the spool write fails
  s6 --> s9: the spool write works or fails
  class s5 added
  class s6 added
  class s9 added
  class s1 changed
  class s4 changed
  class s7 changed
```

Events added: `not_sent` (no connection, no token), `timed_out` (a request was sent and no full answer came), `budget_ended`. Event removed: `unavailable` (split into the two above). `refused` now also carries `token_rejected` (401, 403) and `too_large` (413) as reasons.

Which code fires each new event: the transport, from the HTTP client's result. A connect failure or a missing token fires `not_sent`. A receive timeout, a closed connection after the request went out, or a 5xx fires `timed_out`.

Rules checked (all hold; TLC reached 75 states and 126 steps):

- R1. The CLI says "not saved" only when the board does not have the request and the spool does not have it.
- R2. After a reply timeout the CLI never says "not saved".
- R3. When the board answers, the caller gets that answer (saved, refused or out of order).
- R6. The CLI says "saved" only when the board has the request.
- R7. The CLI says "queued" only when the spool has the request and the board was not reached.
- R8. Each delivery ends with a reply.

Not in the model: R4 (one request id per delivery) and R5 (the budget) are checked by tests, not by the model. The model leaves out the board's receipt logic, time and the spool replay. The chart hides the resend steps inside Confirming.

Formal check: not recommended. The machine guards duplicate cards, not money, metrics or permissions; the transport tests cover each row.

## Flows

### An ask on a slow board (the case that makes duplicate cards today)

```mermaid
sequenceDiagram
  participant A as Agent
  participant C as foreman CLI
  participant B as Board /api/commands
  participant R as agent_receipts
  A->>C: foreman ask decision ...
  C->>B: POST request (id X)
  Note over C: Delivery: sending
  B->>R: run command, store receipt X
  B--xC: answer arrives after the 2 s reply limit
  Note over C: Delivery: timed_out, now confirming
  C->>B: POST the same request (id X)
  B->>R: read receipt X
  B-->>C: stored result: pending card X
  Note over C: Delivery: accepted, finished saved
  C-->>A: X, exit 0
  A->>C: foreman wait X
```

### The board has the ask but never answers in the budget

```mermaid
sequenceDiagram
  participant A as Agent
  participant C as foreman CLI
  participant B as Board
  participant S as spooled_events
  A->>C: foreman ask decision ...
  C->>B: POST request (id X)
  B--xC: no answer
  loop until the 40 s budget ends
    C->>B: POST the same request (id X)
    B--xC: no answer
  end
  Note over C: Delivery: budget_ended, spooling after a timeout
  C->>S: insert request X (no effect if X is there)
  C-->>A: kind unknown, hint "foreman wait X", exit 5
  A->>C: foreman wait X
  Note over B,S: The spool worker replays X. The board has receipt X, so no second card is made.
  C-->>A: pending, then the answer
```

### Failure path that matters most: nothing reached the board

```mermaid
sequenceDiagram
  participant A as Agent
  participant C as foreman CLI
  participant B as Board (down)
  participant S as spooled_events (Postgres down)
  A->>C: foreman ask decision ...
  C-xB: connect fails
  Note over C: Delivery: not_sent, spooling
  C-xS: spool write fails
  Note over C: Delivery: finished not_saved
  C-->>A: kind not_saved, hint "run the command again", exit 6
```

## UI

Skipped: the spec changes no page. The only visible output is CLI text, and its wording is left to the builder.
