---
id: fm-df9.2
title: "Peek: see a session's live output in a panel over the page you are on"
type: task
status: closed
priority: 2
parent: fm-df9
blocked_by: ["fm-df9.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged as PR 58; try-it and merge cards answered"
---

Spec: `docs/specs/sessions-navigation.md`. Design pack: `docs/specs/sessions-navigation.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## What to build

One peek panel that every page can open, with its own process on the board, so a page does not need to know about it. It uses the shared reader steps of the ticket before this one.

- Header: the state badge and status line (the shared component as it exists when you build), the session's name and kind, "from <coordinator>" for a build, then Open page, Focus terminal (same on and off states as on the session page) and Close.
- Body, live: the last 200 lines, read one time per second while the panel is open and the browser tab is visible, with the output tab's colours and links. An open peek saves the last screen as the output tab does.
- Body, other states: Loading "Reading the terminal…" with the output skeleton; tmux error with the output tab's line and the last output marked as old; ended with the saved screen and its time line; ended with "No output was saved for this session."; a stale id with "This session is not on the board." and Close.
- Opens from: a Peek button (eye icon, tooltip and accessible name) beside Focus terminal on each tree row and grid card, also ended rows; the session name in a card's "Asked by" line (it is a link to the session page today); a Peek button on each row of the "Waiting on you" strip. A card with an unknown source has no peek. A session's own page has no Peek button for that session.
- Closes with Esc, Close or a click outside. A second peek replaces the first. Going to another page closes it.
- On Sessions and Needs you the address gets `peek=<session id>` beside the page's own values, so a reload keeps the peek and Back closes it. On other pages the address does not change.
- At 820 the panel covers the full content area.
- The panel states are a `Foreman.Fsm` machine sent to the browser as data, as the notification-permission machine is today. This ticket builds the "page only" and "peek open" states; the next two tickets add the rest.

Covers decision 1 and the peek rows of decision 4. "A peek counts as seeing the session" is a later ticket.

## State (from the design pack; this ticket builds s0 and s2)

```mermaid
stateDiagram-v2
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
```

## Flow (from the design pack)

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

## Acceptance

- [ ] From an open card in Needs you with text typed in its box, click the "Asked by" name: the peek shows live output within 2 s; Esc closes it; the card is open and the text is kept.
- [ ] With a fake tmux runner: the pane is read only while the peek is open and the tab is visible, and reading stops within 2 s after either ends.
- [ ] A reload with `?peek=<id>` on Sessions and on Needs you shows the same peek; Back closes it; a stale id shows the not-found state.
- [ ] Each state in the list above has a LiveView test.
- [ ] On a session's own page there is no Peek button for that session; a peek of another session there starts one reader for that pane only.
- [ ] The Peek and Focus terminal buttons do not make a row taller.
- [ ] The panel keeps focus inside while open and gives it back to the control that opened it.
- [ ] `verify ui` of the peek (live, ended, error, not found) at 1440 and 820, light and dark.
