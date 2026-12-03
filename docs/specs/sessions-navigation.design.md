# Design pack: Sessions navigation

Spec: `docs/specs/sessions-navigation.md` · Drawn at: foreman `870b368` · Legend: green = added, amber = changed, red = removed

## Data

Skipped: the spec changes no table or column. The peek reads panes and saves the last screen through the existing `session_captures` rows, as the session page's output tab does. The highlight, the open panel and the picker's text live in the browser and the address bar.

## State

### Pane reader: now and proposed

from: `Foreman.PaneReader` (`lib/foreman/pane_reader.ex`), at `870b368`; its effects are run by the session page (`lib/foreman_web/live/session_live.ex:484-534`).

```mermaid
stateDiagram-v2
  [*] --> off
  off --> polling: the pane is live and the output is shown and the tab is visible
  polling --> paused: the output is hidden or the tab is hidden
  paused --> polling: shown again
  polling --> tmux_error: tmux does not answer
  tmux_error --> retrying: retry
  retrying --> polling: tmux answers
  polling --> off: the pane is gone
```

The machine does not change. Changed (amber): who runs it. Today one instance per open session page, with its timer, capture and save steps private to that page. After this spec the same steps live in one shared place, used by the output tab and by the peek panel; "the output is shown" is true for a peek while the peek is open.

### Panels over a page: proposed (new machine)

Model-checked with TLC. Report page: https://claude.ai/artifact/3PKxKT8mCmqj55ffPvYwUt. Model files `Panels.tla`, `Panels.cfg`, `view.ts` in the coordinator's scratch folder `sc-nav`; rerun with `~/.agents/skills/statechart/scripts/statechart Panels.tla --config Panels.cfg --view view.ts --out out2`.

```mermaid
stateDiagram-v2
  classDef added fill:#d9f2e3,stroke:#2e8b57,color:#123
  s0: Page only
  s2: Peek open
  s3: Picker open
  s1: Key list open
  s5: Picker open over the peek
  s4: Key list open over the peek
  [*] --> s0
  s0 --> s2: you open a peek
  s0 --> s3: you press /
  s0 --> s1: you press ?
  s2 --> s0: you press Esc
  s2 --> s5: you press /
  s2 --> s4: you press ?
  s3 --> s0: Esc, or Enter on a row
  s3 --> s2: Shift+Enter on a session
  s1 --> s0: you press Esc
  s5 --> s2: Esc, or Shift+Enter on a session
  s5 --> s0: Enter on a row
  s4 --> s2: you press Esc
  class s2 added
  class s3 added
  class s1 added
  class s5 added
  class s4 added
```

Events and what fires them: a click on a Peek control or `Space` on a highlighted row (open a peek); the key handler (`/`, `?`, Esc, Enter, Shift+Enter); a page change (closes all). The machine and the key table are declared on the board side and sent to the browser as data, the way the notification-permission machine is today.

Rules checked (all hold; TLC reached 16 states and 68 steps):

- One peek at a time.
- The board reads a pane for a peek only while that peek is open and the browser tab is visible.
- While a peek is open in a visible tab, its pane is read.
- The picker and the key list open over a peek, never under it, so Esc closes the thing on top.
- At most two panels are open: a peek and one panel over it.
- While the picker is on top, the keyboard types into its box.

Not in the model: "a key never acts while I type in a box" (it is the guard on the key steps; the key table's test proves it), the highlight, the address bar, and the panels that exist today (the request drawer, the ticket sheets, the Needs you document panel). The walkthrough covers Esc order with those.

Formal check: not recommended. Nothing costly is guarded here.

## Flows

### Peek from a card, then back to the card

```mermaid
sequenceDiagram
  participant U as Ryan
  participant C as Needs you (open card)
  participant K as Peek panel
  participant R as Pane reader (shared steps)
  participant T as tmux
  U->>C: clicks the session name in "Asked by"
  C->>K: Panels: open a peek (address gets peek=<id> beside card=<id>)
  K->>R: PaneReader: polling
  loop one time per second while the peek is open and the tab is visible
    R->>T: capture the last 200 lines
    R-->>K: output, only when it changed
  end
  U->>K: Esc
  K->>R: PaneReader: paused, then off; the last screen is saved
  K-->>C: the card is as it was, with its text box content
```

### Jump with the picker

```mermaid
sequenceDiagram
  participant U as Ryan
  participant H as Key handler
  participant P as Picker
  participant B as Board
  U->>H: / (no text box has focus)
  H->>P: Panels: picker open, focus in its box
  P->>B: list of live sessions, pending cards, pages
  U->>P: types "rel"
  P-->>U: matching rows, matched letters marked
  U->>P: Enter
  P->>B: go to that session's page (Panels: page only)
```

Failure path that matters most: Ryan types in a text box. The key handler sees a focused text box and passes every key through except Esc, so `j`, `n`, `g`, `/` and `?` type their letter. This is one function with one table and has its own test.

## UI

Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. Built on the board's real Sessions page (the real tree) with its compiled CSS and its real badge, button, panel and terminal components, at 1440 and 820, light and dark. The three panels are new and drawn by hand in the board's styles.

Changed screens: every page (the key handler, the picker, the key list, the peek panel); the Sessions page (highlight, Peek buttons); Needs you (highlight, the "Asked by" name opens a peek, Esc order of its document panel).

| Panel | State | Copy |
|---|---|---|
| Peek | Loading | "Reading the terminal…" with the output skeleton |
| Peek | Live | Header (badge, status line, name, kind, "from <coordinator>", Open page, Focus terminal, Close) + output |
| Peek | Live, tmux error | "Cannot read the terminal: tmux does not answer." with Try again now, and the last output marked as old |
| Peek | Ended, saved screen | The ended header + "Saved <time> ago…" + the screen |
| Peek | Ended, no screen (empty) | "No output was saved for this session." |
| Peek | Session not found (error) | "This session is not on the board." with Close |
| Picker | Empty box | Placeholder "Go to a session, a card or a page"; the full list |
| Picker | Results | The filtered list, matched letters marked |
| Picker | No results (empty) | "Nothing matches "<text>"." and, with a chip on, a "Remove the <status> filter" button |
| Picker | No sessions and no cards | The pages only |
| Key list | | "Keys", the key table in two columns, "Esc closes this. Keys do nothing while you type in a box." |
| List | Highlight | A 2 px outline in the primary colour on one row |

`ux-critique` findings:

- Open, for the build: at 820 the peek covers the content area only; in the mockup it leaves a thin strip of the nav.
- Open, for the build: Peek and Focus terminal are two icon buttons side by side; each needs a tooltip and an accessible name, and the pair must not make the row taller. (The first mockup pass made the rows taller; that was fixed in the mockup.)
- Open, for the build: a status chip that is on needs a clear "on" style.
- Accepted: the highlight is an outline, so it reads in both themes.
- Accepted: the key list is shown at 1440 light and 820 dark only.
