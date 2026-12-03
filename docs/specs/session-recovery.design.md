# Design pack: Recovery after a restart

Spec: `docs/specs/session-recovery.md` · Drawn at: foreman `b2c9642` · Legend: green = added, amber = changed, red = removed

## Data

from: `lib/foreman/agent_session.ex:15-37` and `lib/foreman/session_capture.ex:5-11`, at `b2c9642` (read by the fact pass and the cold reader).

```mermaid
erDiagram
  agent_sessions ||--o| session_captures : "last screen"
  restart_batches ||--o{ restart_batch_rows : has
  agent_sessions ||--o{ restart_batch_rows : "listed in"
  agent_sessions {
    uuid id PK
    text state
    timestamp state_at
    timestamp ended_at
    text conversation_id
    text model
    text end_reason "+ column: stopped, parked, exited, pane_gone, restart"
    text ended_from "+ column: the state just before it ended"
  }
  session_captures {
    uuid session_id PK
    text output "last 200 lines"
    text reason "exit, stop, park, poll"
    timestamp captured_at
  }
  restart_batches {
    bigint id PK "+ table"
    text state "offered, resuming, done, dismissed, expired, interrupted"
    timestamp restarted_at
    text tmux_socket
  }
  restart_batch_rows {
    bigint batch_id FK "+ table"
    uuid session_id FK
    boolean checked
    text result "waiting, starting, resumed, not_resumed, unconfirmed, skipped"
    text reason
  }
```

| Migration | What it does | Reversible | Backfill | Rows |
|---|---|---|---|---|
| Add `end_reason` and `ended_from` to `agent_sessions` | Stores why a session ended and what it was doing | Yes | None; null shows as today's guessed text | All new ends |
| Create `restart_batches` and `restart_batch_rows` | Stores an open batch, the checks and each row's result, so a board restart loses nothing | Yes | None | One batch per restart |

The board also stores the last tmux server start time it saw per socket; where it lives is left to the builder. `session_captures` does not change.

## State

### Session lifecycle: now

from: `lib/foreman/session_lifecycle.ex` at `b2c9642`. Only the end transitions matter here.

```mermaid
stateDiagram-v2
  live --> ended: stop / save capture, close pane
  live --> ended: pane_gone or exited / save capture
  live --> parked: park or idle_timeout
  ended --> starting: resume [resumable]
  parked --> starting: resume [resumable]
```

Two facts from the code: the `save capture` effect of `pane_gone` is thrown away by the function that ends missing rows, and no launcher fires `exited`. So today a session that ends by itself or in a restart keeps no screen and no reason.

No transition changes. Changed: which code fires `exited` (the launch lines' capture call, + new), and the end step stores `end_reason` and `ended_from` (+ new).

### Restart batch: proposed

Model-checked with TLC for one coordinator and one build. Report page: https://claude.ai/artifact/H3c9qzaFxcpJbfm3EbqC7B. Model files `Batch.tla`, `Batch.cfg`, `view.ts` in the coordinator's scratch folder `sc-recovery`; rerun with `~/.agents/skills/statechart/scripts/statechart Batch.tla --config Batch.cfg --view view.ts --out out3`.

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  s0: Offered, banner with the list
  s1: Resuming, the coordinator is next
  s5: Resuming, the coordinator starts
  s2: Resuming, the build is next
  s6: Resuming, the build starts
  s7: Resuming, all rows finished
  s8: Done, results shown
  s3: Dismissed
  s4: Expired after 24 h
  s9: Interrupted by a second restart
  [*] --> s0
  s0 --> s1: you press Resume
  s0 --> s2: you press Resume (coordinator unchecked)
  s0 --> s3: you press Dismiss
  s0 --> s4: 24 h pass
  s1 --> s5: the board starts the next session
  s1 --> s2: it runs already, skipped
  s5 --> s2: the session is live, the start fails, or the board restarts
  s2 --> s6: the board starts the next session
  s2 --> s7: it runs already, skipped
  s6 --> s7: the session is live, the start fails, or the board restarts
  s7 --> s8: the last row finishes
  s8 --> s3: you press Dismiss
  s1 --> s9: tmux restarts again
  s8 --> s9: tmux restarts again
  s9 --> s0: a new batch is offered
  class s0 added
  class s1 added
  class s2 added
  class s3 added
  class s4 added
  class s5 added
  class s6 added
  class s7 added
  class s8 added
  class s9 added
```

Rules checked (all hold; TLC reached 138 states and 244 steps):

- Nothing starts before you press the button.
- A session you unchecked never starts from the banner.
- A session starts at most one time from one batch, also when the board restarts in the middle.
- A coordinator is resumed, failed or skipped before its build starts.
- Two sessions never start at the same time.

Not in the model: the "interrupted" state and "at most one batch is open" (added after the cold read; tests cover them), the 2 s and 60 s pace, the default checks (idle over 24 h, paid model), and a second restart that adds sessions to an offered batch.

Formal check: not recommended. The rule that matters for money ("nothing starts before the press") is one guard and has its own test.

## Flows

### A tmux restart, then Resume

```mermaid
sequenceDiagram
  participant T as tmux
  participant M as SessionMonitor
  participant L as Session lifecycle
  participant B as Restart batch
  participant U as Ryan (Sessions page)
  participant R as Resume code
  T->>T: server restarts (new start time)
  M->>T: list panes on both sockets
  M->>L: Session: pane_gone for each live row on that socket (end_reason restart, ended_from kept)
  M->>B: Batch: offered, one row per session
  B-->>U: banner with the list and default checks
  U->>B: unchecks one build, presses Resume
  B->>R: resume the main coordinator
  R-->>B: left "starting" (Row: resumed)
  B->>R: resume the next coordinator, then each checked build (Pi builds on their stored model, pinned)
  R-->>B: Row: resumed, not resumed, unconfirmed or skipped
  B-->>U: "<k> resumed, <m> not resumed." [Dismiss]
```

### Failure path that matters most: the board restarts in the middle

```mermaid
sequenceDiagram
  participant B as Restart batch (stored)
  participant R as Resume code
  participant Bd as Board
  B->>R: start ai-chat-s106 (Row: starting, saved before the launch)
  Bd->>Bd: the board restarts
  Bd->>B: load the open batch
  Note over B: a row still "starting" is not started again. It becomes "resumed" when its session is live, else "not resumed".
  B->>R: continue with the rows that are "waiting"
```

### The last screen

```mermaid
sequenceDiagram
  participant A as Agent in a pane
  participant W as Launch line
  participant C as foreman CLI
  participant S as session_captures
  participant M as SessionMonitor
  loop while the session runs, at most one time per 60 s, only when output changed
    M->>S: save the last 200 lines (source poll)
  end
  A->>W: the agent command exits
  W->>C: foreman session capture (source exit)
  C->>S: save; a poll never replaces it
  C->>M: Session: exited (default-server rows end here, end_reason exited)
```

## UI

Mockup: https://claude.ai/artifact/SVqX4JNiE5c3TcMdGpNYV8. Built on the board's real Sessions page with its compiled CSS and its real panel and button components, at 1440 and 820, light and dark. It shows the banner's three states stacked; the real page shows one.

Changed screens: the Sessions page (banner above the tree) and the session detail page for an ended session (header copy, screen caption).

| Screen | State | Copy |
|---|---|---|
| Sessions | Empty | No open batch: no banner |
| Sessions | Offered | "<n> sessions ended when tmux restarted, <time> ago." · list · [Resume <k> sessions] [Dismiss] |
| Sessions | Offered, none can resume | "... None of them can resume." · list with reasons · [Dismiss] |
| Sessions | Offered, nothing checked | Button off: "Resume 0 sessions" |
| Sessions | Resuming (loading) | Per row: Waiting · Starting… · Resumed · Started, not confirmed · Not resumed: <reason> · Skipped: already running. "Resuming <i> of <k>…" |
| Sessions | Done (success or partial) | "<k> resumed, <m> skipped, <j> not resumed." · [Dismiss] |
| Sessions | Error | tmux cannot be read: the existing line, no batch |
| Ended session | Header | "Ended <time> ago, when tmux restarted." (and the other reasons in spec decision 9) |
| Ended session | Screen caption | "Screen from <time> ago, saved <n> s before the session ended." or "... saved when the agent exited." |
| Ended session | No screen | "No output was saved for this session." (today's text; rare after this work) |

`ux-critique` findings:

- Fixed in the mockup: after Resume is pressed the checkboxes go away and only the chosen rows stay.
- Added after the spec review: a paid-model Pi build is not checked and says why.
- Open, for the build: the result text has no icon; add the board's state dot so a failed row stands out by more than its words.
- Accepted: at 820 each row takes two lines.
- Not real in the mockup: "Loading sessions…" under the banners.
