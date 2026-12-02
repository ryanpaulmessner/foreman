# Design pack: One safe way to type into a pane

Spec: `docs/specs/safe-send.md` · Drawn at: foreman `795b998` · Legend: green = added, amber = changed, red = removed

## Data

from: `priv/repo/migrations/20261106183843_create_queued_notes.exs` and `lib/foreman/queued_note.ex`, at `795b998` (columns read by the cold reader, machine read by the coordinator).

```mermaid
erDiagram
  agent_sessions ||--o{ queued_notes : "target (coordinator_id)"
  approval_requests ||--o{ queued_notes : "about (request_id)"
  queued_notes {
    bigint id PK
    text kind "~ answer, relaunch + card_question, message, note_to_all, cli_send"
    text state "~ queued, sending, sent, failed, withdrawn + entered, not_entered, expired, session_ended, sent_not_started"
    uuid coordinator_id FK "~ the target: any live session, not only a coordinator"
    uuid subject_id
    uuid request_id "~ unique index removed: a card can have several messages"
    text text
    text reason
    timestamp claimed_at
    timestamp done_at
    uuid sender_id "+ column: the session that sent it (null for Ryan)"
    timestamp hold_until "+ column: when a waiting message expires (null = no limit)"
  }
```

| Migration | What it does | Reversible | Backfill | Rows |
|---|---|---|---|---|
| Replace the unique index on `request_id` with a plain index | A card can have more than one message over time | Yes, while no card has two rows | None | Not counted |
| Add `sender_id` and `hold_until`, allow the new kinds and states | The queue can hold every message kind | Yes | None; existing rows keep their kind and state | Not counted |

The column `coordinator_id` keeps its name unless the builder renames it with a reversible migration (an ask-first boundary covers dropping data).

## State

### Queued note machine: now

from: the `transition` lines of `Foreman.QueuedNote` (`lib/foreman/queued_note.ex:27-57`), at `795b998`.

```mermaid
stateDiagram-v2
  [*] --> queued
  queued --> sending: tick [coordinator is live] / save claim, type note
  sending --> sent: typed
  sending --> queued: not_idle (nothing was typed)
  sending --> failed: typing_failed
  sending --> failed: tick [attempt older than 60 s]
  queued --> withdrawn: withdraw
```

### Pane message machine: proposed

Model-checked with TLC. Report page: https://claude.ai/artifact/Wa3uxWqNJu5kQygWbn8sPc. Model files `Send.tla`, `Send.cfg`, `view.ts` in the coordinator's scratch folder `sc-safe-send`; rerun with `~/.agents/skills/statechart/scripts/statechart Send.tla --config Send.cfg --view view.ts --out out3`.

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  classDef changed fill:#fdf0c8,stroke:#b8860b,color:#123
  s0: Waiting to send
  s3: Typing, last check before the keys
  s6: Typing, text is in the box
  s7: Entered, watching for a start
  s10: Sent, started
  s9: Sent, not started
  s8: Not entered (text in box, no Enter)
  s5: Failed while typing
  s1: Cancelled, nothing typed
  s2: Expired, nothing typed
  s4: Session ended, nothing typed
  [*] --> s0
  s0 --> s3: the prompt is empty and the agent is idle
  s3 --> s0: the board checks the box again (not empty now)
  s3 --> s6: the board types the text
  s6 --> s7: the board reads the box before Enter (exactly our text)
  s6 --> s8: the board reads the box before Enter (other text, or not readable)
  s7 --> s10: the agent starts to work
  s7 --> s9: 10 s pass
  s3 --> s5: the board restarts
  s6 --> s5: the board restarts
  s0 --> s1: you cancel
  s0 --> s2: the hold time ends
  s0 --> s4: the session ends
  class s6 added
  class s7 added
  class s8 added
  class s9 added
  class s2 added
  class s4 added
  class s10 changed
  class s3 changed
  class s0 changed
```

Mapping to today's names: Waiting to send = `queued`; the two Typing states = `sending`; Sent, started = `sent`; Failed while typing = `failed`; Cancelled = `withdrawn`.

Events added: the read before Enter (two results), `started`, `start_timeout`, `hold_ended`, `session_ended`. Which code fires them: the queue monitor's tick (hold time, session ended, claim), the typing function (the two box reads), and the session lifecycle (`output_changed` on the target fires `started`).

Rules checked (all hold; TLC reached 189 states and 659 steps):

- A text is typed at most one time.
- Enter is pressed only when the box holds exactly the text the board typed.
- When other typing is in the box, no Enter is pressed.
- No key is typed without an empty-box check just before it.
- Expired, cancelled and session ended mean that nothing was typed.
- A message that waits has typed nothing, so it can be cancelled.

Rule that broke in the first run, and what changed: "nothing is typed while the agent works" broke on this path: the board checks (empty, idle) → you send your own text → the agent works → the board types. The check and the keys are milliseconds apart and tmux cannot join them. The spec now says so as a known limit, and the read before Enter stops the text from being sent in that case (state: not entered).

Not in the model: the per-pane lock for several messages, the hold times, and a restart after Enter. Tests cover them.

Formal check: not recommended. The worst result is a text in a prompt box without Enter, which Ryan sees and removes.

## Flows

### Ask on a card while the agent works

```mermaid
sequenceDiagram
  participant U as Ryan
  participant C as Card (Needs you)
  participant Q as Message queue
  participant L as Session lifecycle (target)
  participant T as Typing function
  participant P as Pane
  U->>C: types a question, presses Ask
  C->>Q: new message, kind card question (Message: waiting)
  C-->>U: "Waiting to send: <session> is working." [Cancel]
  L-->>Q: target becomes idle
  Q->>T: claim (Message: typing), take the pane lock
  T->>P: read the box: empty
  T->>P: type the tagged text
  T->>P: read the box: exactly our text
  T->>P: Enter (Message: entered)
  L-->>Q: target goes to working within 10 s (Message: sent, started)
  Q-->>C: the question shows in the thread
```

### Failure path that matters most: Ryan types at the same moment

```mermaid
sequenceDiagram
  participant U as Ryan
  participant T as Typing function
  participant P as Pane
  participant Q as Message queue
  T->>P: read the box: empty
  U->>P: starts to type "also check"
  T->>P: types the tagged text
  T->>P: read the box: "also check[card question ...] ..."
  Note over T: not exactly our text: no Enter
  T->>Q: Message: not entered
  Q-->>U: "Not sent: <session>'s prompt had other text..." [Focus terminal]
```

### A coordinator messages its build

```mermaid
sequenceDiagram
  participant K as Coordinator
  participant C as foreman CLI
  participant B as Board (queue)
  participant P as Build pane
  K->>C: foreman send ai-chat-s106 "Fix finding 2, then report." --timeout 60
  C->>B: new message, kind cli send, hold 60 s
  B->>P: (as above) check, type, check, Enter
  B-->>C: sent, started
  C-->>K: exit 0
  Note over K,C: Build still busy after 60 s: "expired, nothing was typed", its own exit code. The coordinator can send again.
```

## UI

Mockup: https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe. Built from the board's compiled CSS with its real status line, button and message form components in the real page frame, at 1440 and 820, light and dark. The card frame around the footer is rebuilt by hand and is approximate.

Changed screens: the open card on Needs you (footer), the session detail page (Send message), the Sessions page (Note to all coordinators).

| Screen | State | Copy |
|---|---|---|
| Card | Waiting to send | Info line: "Waiting to send: <session> is working." with Cancel |
| Card | Sent | The question shows in the thread, as today |
| Card | Sent, not started | "Sent. <session> did not start to work on it." with Focus terminal |
| Card | Not entered | "Not sent: <session>'s prompt had other text. The question is in its prompt box without Enter." with Focus terminal |
| Card | Cancelled by the card | Thread entry: "Not sent: the card was answered first." |
| Card | Session ended (error) | Today's ended-session copy with the text in the copy field |
| Session page | Empty | Box and Send, on for every live session |
| Session page | Waiting to send | "Waiting to send: <session> is working." with Cancel; the box is off |
| Session page | Sent (success) | "Sent <time> ago." for 10 s |
| Sessions page | Note result list | One row per coordinator: "Sent", "Waiting to send (working)", "Not sent: still busy after 10 min", "Not sent: ended" |
| All | Loading | None: each line comes from stored state with the page render |

`ux-critique` findings:

- Open, for the build: the note-to-all rows show status as text only; add the board's state dot so colour and text both carry it.
- Open, for the build: one question waits per card; the info line and Cancel must make that clear while the Ask button is off.
- Accepted: "Sent, not started" uses the info style, because the text did arrive.
- Not real in the mockup: the card head padding and "Connecting…".
