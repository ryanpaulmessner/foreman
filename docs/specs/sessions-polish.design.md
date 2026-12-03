# Design pack: Sessions attention

Spec: `docs/specs/sessions-polish.md` · Drawn at: foreman `b26e52f` · Legend: green = added, amber = changed, red = removed

## Data

from: `lib/foreman/agent_session.ex:15-37` and the pending-cards query `Foreman.Requests.pending` (`lib/foreman/requests.ex:279-285`), at `b26e52f` (read by the fact pass and the cold reader). The fact pass found no seen, pin or snooze data today.

```mermaid
erDiagram
  agent_sessions ||--o{ snoozes : "session snooze"
  approval_requests ||--o{ snoozes : "card snooze"
  agent_sessions {
    uuid id PK
    text state
    timestamp state_at
    timestamp finished_at "+ column: last time it went from working to idle"
    timestamp seen_at "+ column: last time Ryan saw it"
    timestamp pinned_at "+ column: null = not pinned; the pin order"
  }
  approval_requests {
    uuid id PK
    text state "pending and others"
  }
  snoozes {
    bigint id PK "+ table"
    text subject_type "card or session"
    uuid subject_id
    timestamp until
    text state "snoozed, woke, ended"
    text woke_reason "time, by hand, early"
    timestamp woke_at
  }
```

| Migration | What it does | Reversible | Backfill | Rows |
|---|---|---|---|---|
| Add `finished_at`, `seen_at`, `pinned_at` to `agent_sessions` | Stores the done fact and the pin | Yes | None; null means never finished, never seen, not pinned, so no old session shows "Done" | All live rows from then on |
| Create `snoozes` | One open snooze per card or session, kept over a board restart | Yes | None | One row per snooze |

Changed query: "pending cards" gets a second form, "pending and not snoozed", used by the Needs you list, the inbox number, the request drawer, the notifications and the Sessions strip. All other readers keep the full list.

## State

### Session lifecycle: now and proposed

from: `lib/foreman/session_lifecycle.ex` at `b26e52f`. No state and no transition changes. "Done" is not a lifecycle state: it is the idle state plus the two stored times. The transitions that write the times:

```mermaid
stateDiagram-v2
  working --> idle: quiet / + set finished_at (and seen_at when Ryan looks)
  idle --> working: output_changed
  waiting_question --> idle: last_card_closed (finished_at is kept)
  starting --> working: output_changed
```

After a resume, the first `quiet` does not set `finished_at`.

### The Done mark and a session snooze: proposed

Model-checked with TLC for one coordinator session. Report page: https://claude.ai/artifact/GktsSnB2uTh5SMBkexi4Na. Model files `Attn.tla`, `Attn.cfg`, `view.ts` in the coordinator's scratch folder `sc-attention`; rerun with `~/.agents/skills/statechart/scripts/statechart Attn.tla --config Attn.cfg --view view.ts --out out2`.

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  w: Working
  i: Idle
  d: Done (not seen)
  q: Waiting on you
  s: Snoozed
  [*] --> w
  w --> d: the agent ends its turn, you do not look
  w --> i: the agent ends its turn, you look (or first idle after a resume)
  d --> i: you look at it
  i --> d: you mark it as not seen
  d --> w: the agent starts a turn
  i --> w: the agent starts a turn
  w --> q: the agent asks you
  q --> w: you answer
  w --> s: you snooze it
  i --> s: you snooze it
  d --> s: you snooze it
  s --> q: the agent asks you (early wake)
  s --> w: the snooze time comes, or you press Wake (shows its real state)
  class d added
  class s added
```

Rules checked (all hold; TLC reached 107 states and 403 steps):

- Only an idle session shows Done.
- A session you look at never shows Done.
- The first idle after a resume is not Done.
- A session that waits on you is never hidden by a session snooze.
- A finish notification is sent only for a session you do not look at, and never while it is snoozed.

Not in the model: card snoozes, pins, the 5 s notification delay, builds with a live coordinator, the "Back from snooze" notification, and time. Tests cover them.

### Snooze: proposed (new machine)

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  [*] --> snoozed: Ryan picks a time
  snoozed --> snoozed: Ryan picks another time
  snoozed --> woke: the time comes (time)
  snoozed --> woke: Ryan presses Wake or Undo (by hand)
  snoozed --> woke: card changed, or session waits on Ryan (early)
  snoozed --> ended: the card closes or the session ends
  class snoozed added
  class woke added
  class ended added
```

Which code fires the events: the board's 3 s tick (time), the page (Wake, Undo, a new time), the card thread and `ask update` (card changed), the session lifecycle (`asked`, `permission_prompt`, `usage_limit` on a snoozed session), and the request and session end paths.

Formal check: not recommended. A wrong snooze hides a card for hours at most, and every snooze ends at its time.

## Flows

### A coordinator finishes while Ryan works elsewhere

```mermaid
sequenceDiagram
  participant P as Coordinator pane
  participant M as SessionMonitor
  participant L as Session lifecycle
  participant N as Notifications
  participant U as Ryan
  P->>P: the turn ends
  M->>P: read status and tmux clients (no focused client shows this pane)
  M->>L: Session: quiet, finished_at set
  Note over L: idle, finished_at later than seen_at: Done
  M->>N: after 5 s, still Done: "<session> finished"
  N-->>U: macOS and browser notification
  U->>P: switches to that pane in the terminal
  M->>P: two ticks: the pane is active in a focused client
  M->>L: seen_at set: Idle
```

### Snooze a card, early wake

```mermaid
sequenceDiagram
  participant U as Ryan
  participant C as Card (Needs you)
  participant S as Snooze
  participant A as Asking agent
  participant N as Notifications
  U->>C: Snooze, Tonight
  C->>S: Snooze: snoozed until 19:00
  Note over C: out of the list, the count, the drawer and the notifications. The agent keeps waiting.
  A->>C: foreman card-reply (new facts)
  C->>S: Snooze: woke (early)
  S->>N: "Back from snooze: <question>"
  N-->>U: notification, the card is back in the list
```

Failure path that matters most: the board restarts while snoozes are open. On start it loads the open snoozes and wakes each one whose time has passed, with one notification each.

## UI

Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb. Built on the board's real Sessions page (the real tree) with its compiled CSS and real badge, panel and button components, at 1440 and 820, light and dark. The Needs you part has a hand-built card frame.

Changed screens: Sessions page (tree and grid), session detail page (badge), Needs you (open card, list end, empty state), request drawer (snoozed cards left out).

| Screen | State | Copy |
|---|---|---|
| Sessions row | Done | "Done" · "finished <time> ago" |
| Sessions row | Waiting, card snoozed | "Waiting on you" (soft) · "snoozed until <time>" |
| Sessions strip | Has items | "Waiting on you <n>" · "Done <m>" |
| Sessions strip | Empty | Not shown, as today |
| Pinned group | Has pins / none | "Pinned <n>" and rows / not shown |
| Folded coordinator | Builds wait or are done | "<n> waiting · <m> done" |
| Snoozed group (Sessions) | Has items / none | "Snoozed <n>" folded, rows with "until <time>" and Wake / not shown |
| Row actions | | Pin or Unpin · Snooze (1 hour, Tonight, Tomorrow, each with its clock time) · Mark as seen or Mark as not seen |
| Snooze failed | Error | "Not snoozed. Try again." |
| Needs you card | Snooze action | "Snooze" · 1 hour · Tonight · Tomorrow |
| Needs you | After snooze (success) | "Snoozed until <time>." with Undo, 10 s |
| Needs you | Snoozed group | "Snoozed <n>" folded, rows with the card title, "until <time>" and Wake |
| Needs you | Empty, some snoozed | "Nothing needs you now. <n> snoozed." |
| Needs you | Empty, none snoozed | Today's text |
| All | Loading | None: all states come with the page render |

`ux-critique` findings:

- Open, for the build: the row actions are icons under the badge in the mockup. Put them at the row's right end beside Focus terminal, each with a tooltip and an accessible name, and keep the row height the same on hover (the herdr pattern: the time gives way to the actions).
- Open, for the build: a snoozed session shows only in the Snoozed group; the mockup also shows it in the tree.
- Open, exists today: the Idle badge has no fill; the session status work fixes it.
- Accepted: the Snooze menu shows each choice's clock time.
- Not real in the mockup: the card head padding in the Needs you part.
