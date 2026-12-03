# Design pack: Session status you can trust

Spec: `docs/specs/session-status.md` · Drawn at: foreman `d39e9fb` · Legend: green = added, amber = changed, red = removed

## Approved revision, 2026-12-03

Decision 1 now uses the screen for working and idle in tmux. See
[the spec change](session-status.md#change-on-2026-12-03). The diagrams below
record the original design; replace their `✳` idle-title signal with a prompt
box and their working-title signal with a working screen rule in tmux. Stored
signal names also include `screen`. The lifecycle and nullable-column design
are unchanged. Capture working and unconfirmed Claude panes on every tick;
confirmed idle/waiting panes need a capture only when their mark changes.

## Data

from: `priv/repo/migrations/20261103211112_create_agent_sessions.exs`, `20261104152616_add_lifecycle_to_agent_sessions.exs` and `lib/foreman/agent_session.ex`, at `d39e9fb`. Only the columns that matter here are shown.

```mermaid
erDiagram
  agent_sessions ||--o{ approval_requests : "asks (agent_session_id)"
  agent_sessions {
    uuid id PK
    text name
    text kind
    text harness "claude, pi or null"
    text tmux_server "board or default"
    text pane_id
    text state
    timestamp state_at
    text output_mark "activity fingerprint"
    timestamp output_at
    text report_state "+ column: last state the agent reported"
    bigint report_seq "+ column: counter of that report"
    timestamp report_at "+ column: time of that report"
    text status_signal "+ column: report, title, rule, screen or activity"
    text status_rule "+ column: id of the prompt rule that matched"
  }
  approval_requests {
    uuid id PK
    text kind "session_waiting"
    uuid agent_session_id FK
    jsonb facts "~ for a rule-made card: pane, pid, rule id (no screen digest)"
  }
```

| Migration | What it does | Reversible | Backfill | Rows |
|---|---|---|---|---|
| Add five nullable columns to `agent_sessions` | Stores the last agent report and the evidence for the current status | Yes (drop the columns) | None; null means "no report" and "activity rule" | Not counted; the table has one row for each session the board has known since 2026-11-03 |

`output_mark` and `output_at` stay; the activity rule still uses them. No column is removed.

## State

### Session lifecycle: now and proposed

from: the `transition` lines of `Foreman.SessionLifecycle` (`lib/foreman/session_lifecycle.ex`), at `d39e9fb`. Only the live states and the observed events this spec fires are shown. The spec adds no state and no transition; what changes is which code fires each event (the amber labels).

```mermaid
stateDiagram-v2
  [*] --> starting
  starting --> working: output_changed
  idle --> working: output_changed
  working --> idle: quiet
  working --> waiting_permission: permission_prompt
  idle --> waiting_permission: permission_prompt
  working --> waiting_question: asked
  idle --> waiting_question: asked
  waiting_permission --> working: prompt_cleared
  waiting_question --> idle: last_card_closed
  waiting_usage_limit --> working: output_changed
```

| Event | Fired today by | Fired after this spec by |
|---|---|---|
| `output_changed` | A changed activity mark | ~ Signal result "working": an agent report, the spinner in the terminal title, or (other programs) a changed activity mark |
| `quiet` | The same mark for 120 s | ~ Signal result "idle" on two reads in a row: an agent report, the `✳` title with no prompt rule match, or (other programs) the same mark for 120 s |
| `permission_prompt` | A permission card that opens (hook or `ask`) | ~ Also: a prompt rule with kind permission, or an agent report |
| `asked` | A question card that opens | ~ Also: a prompt rule with kind question, or an agent report |
| `prompt_cleared` | A permission card that closes | ~ Also: the rule has not matched for two reads |
| `last_card_closed` | The last question card that closes | ~ Also: the rule has not matched for two reads |

### What the board shows against what the pane shows (proposed signals)

Model-checked with TLC for one Claude session with no hooks. Report page: https://claude.ai/artifact/YGXbyYqjSqYczp759U9VJQ. Model files `Status.tla`, `Status.cfg`, `view.ts` in the coordinator's scratch folder `sc-session-status`; rerun with `~/.agents/skills/statechart/scripts/statechart Status.tla --config Status.cfg --view view.ts --out out3`.

```mermaid
stateDiagram-v2
  classDef agree fill:#d9f2ee,stroke:#1f8a7a,color:#123
  classDef behind fill:#fdf0c8,stroke:#b8860b,color:#123
  s0: Board Working / Pane agent works
  s1: Board Working / Pane prompt on screen
  s2: Board Working / Pane agent is idle
  s3: Board Waiting on you / Pane prompt on screen
  s4: Board Idle / Pane agent is idle
  s5: Board Waiting on you / Pane agent works
  s6: Board Idle / Pane agent works
  s7: Board Waiting on you / Pane agent is idle
  s8: Board Idle / Pane prompt on screen
  [*] --> s0
  s0 --> s1: the agent shows a prompt
  s0 --> s2: the agent ends its turn
  s1 --> s3: the board reads the pane
  s1 --> s0: you answer in the terminal
  s2 --> s0: the agent starts a turn
  s2 --> s4: the board reads the pane (second read)
  s3 --> s5: you answer in the terminal
  s4 --> s6: the agent starts a turn
  s5 --> s3: the agent shows a prompt
  s5 --> s7: the agent ends its turn
  s5 --> s0: the board reads the pane (second read)
  s6 --> s0: the board reads the pane
  s6 --> s8: the agent shows a prompt
  s6 --> s4: the agent ends its turn
  s7 --> s5: the agent starts a turn
  s7 --> s2: the board reads the pane (second read)
  s8 --> s3: the board reads the pane
  s8 --> s6: you answer in the terminal
  class s0 agree
  class s3 agree
  class s4 agree
  class s1 behind
  class s2 behind
  class s5 behind
  class s6 behind
  class s7 behind
  class s8 behind
```

Teal states: the board and the pane agree. Amber states: the board is one or two reads behind, which is 3 to 6 s with the 3 s tick.

Rules checked (all hold; TLC reached 35 states and 81 steps):

- After the board reads a pane that shows a prompt, the session shows Waiting on you.
- A session does not show Waiting on you when no prompt is on the live screen (it can hold the label for one read after the prompt goes).
- After the board reads a pane where the agent works, the session never shows Idle.
- A session never shows Idle while a prompt it has read is on screen.

Not in the model: cards, agent reports, the Pi extension, the activity rule for other programs, and time. Old output in the scrollback is a value the read steps do not use, so it cannot change the status; the saved-screen tests prove that the real rules read only the live region.

Formal check: not recommended. A wrong status costs a look at the terminal, not money, metrics or permissions.

## Flows

### A Claude session with no hooks shows a permission dialog

```mermaid
sequenceDiagram
  participant P as Claude pane (tmux, default server)
  participant M as SessionMonitor (3 s tick)
  participant D as Decision function
  participant L as Session lifecycle
  participant R as Requests (cards)
  participant U as Ryan
  P->>P: turn runs, title shows a spinner
  M->>P: list panes (title, command, activity)
  M->>D: title = spinner
  D-->>M: working, signal title
  M->>L: Session: output_changed (only if not working)
  P->>P: Bash permission dialog, title no longer a spinner
  M->>P: list panes, then capture the bottom of this pane
  M->>D: title, screen
  D-->>M: waiting, kind permission, rule bash_permission
  M->>L: Session: permission_prompt
  M->>R: open session-waiting card (pane, pid, rule id)
  R-->>U: card in Needs you, notification
  U->>P: answers in the terminal
  M->>P: list panes, capture
  M->>D: title = spinner
  D-->>M: working (first read: rule gone once)
  M->>D: next tick
  D-->>M: working (second read: rule gone twice)
  M->>R: close the card
  M->>L: Session: prompt_cleared
```

Failure path that matters most: the board cannot read the pane (tmux error). The monitor changes nothing, keeps the last status and the page shows "Status from <time>. The board cannot read this pane now." A missing pane is different: it ends the session, as today.

### A Pi build reports its own state

```mermaid
sequenceDiagram
  participant Pi as Pi build (foreman-wait extension)
  participant C as foreman CLI
  participant B as Board
  participant L as Session lifecycle
  Pi->>C: session report --state working --seq 41
  C->>B: report (not queued when the board is down)
  B->>L: Session: output_changed
  Pi->>C: session report --state waiting --kind permission --seq 42
  C->>B: report
  B->>L: Session: permission_prompt, card opens
  Pi->>C: session report --state working --seq 43
  B->>L: card closes, Session: prompt_cleared
  Pi->>C: session report --state idle --seq 44
  B->>L: Session: quiet
  Note over B: A report with seq 40 that arrives now is ignored.
```

## UI

Mockup: https://claude.ai/artifact/2zKujHQoZCm5LhRVi4BKXK. It is the session detail page, built from the live board's rendered markup and compiled CSS, at 1440 and 820, light and dark. It shows the new status line in place and every state of that line.

Changed screen: session detail page (and the same line on the Sessions tree rows, which use the same badge component).

| State | Copy |
|---|---|
| Prompt rule matched | Waiting on you · <prompt name> · <time> ago · seen on screen |
| Terminal title, working | Working · [Round N ·] for <time> · terminal title |
| Terminal title, idle | Idle · for <time> · terminal title |
| Report from the agent | <Status> · <detail> · reported by the agent |
| Activity rule | Working · output <time> ago · activity rule |
| Pane cannot be read (error) | <Last status> · Status from <time>. The board cannot read this pane now. |
| Loading | None: the line comes with the page's first render. |
| Empty | Dead session: no evidence part, as today. |

Next-step panel for a card the board made from the screen: heading "It shows a permission dialog." (or "It asks a question with options."), text "Answer it in the terminal. The board does not type this answer.", one button Focus terminal.

`ux-critique` findings:

- Fixed in the mockup: the next-step button said "Answer on the card" for a prompt the board cannot answer.
- Open, in the spec's page ticket: the Idle badge has no fill today, so it does not read as a badge beside Working. Give it the neutral fill.
- Open, accepted: at 820 a long status line moves the session name and kind to a second row; the status stays first.
- Open, accepted: the words "terminal title" and "activity rule" are the board's own terms. They are short and the `foreman session explain` command prints the long form.
