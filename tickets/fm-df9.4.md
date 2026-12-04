---
id: fm-df9.4
title: "Go-to picker: jump to a session, a card or a page by typing"
type: task
status: closed
priority: 2
parent: fm-df9
blocked_by: ["fm-df9.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged in PR 65 (34cc8a5); try-it answered Works"
---

Spec: `docs/specs/sessions-navigation.md`. Design pack: `docs/specs/sessions-navigation.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## What to build

An overlay in the middle of the page with one text box and a list. `/`, Cmd+K or Ctrl+K opens it from every page (add them to the key table).

- The list, in this order: live sessions (Waiting on you, then Working, then Idle), pending cards, then the pages (Settings and Previews too). A session row shows its state badge, name, kind, ticket and coordinator. A card row shows its question and the session that asked.
- Typing filters: the text is matched against a session's name, ticket, branch and coordinator, a card's question, and a page's name. The matched letters are marked. The match rule and its ranking are yours to choose.
- Status filter: with the box empty, `w`, `k` or `i` followed by Space sets the filter to Waiting, Working or Idle and shows it as a chip in the box, with a clear "on" style; Backspace on an empty box removes it. The chips can also be clicked.
- Up, Down, Ctrl+N and Ctrl+P move; Enter opens the session page, the card or the page; Shift+Enter (or the row's Peek button) opens a session's peek and closes the picker; Esc closes the picker and leaves what was open before it.
- The list is read when the picker opens and is kept current while it is open.
- States: empty box (placeholder "Go to a session, a card or a page", the full list); results; no results ("Nothing matches "<text>"." and, with a chip on, a "Remove the <status> filter" button); no live sessions and no cards (the pages only).
- Add the "picker open" states to the panel machine. While the picker is on top, the keyboard types into its box.

The Done group and the `d` chip are a later ticket. Covers decision 3.

## State (from the design pack; this ticket adds s3 and s5)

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

## Acceptance

- [ ] `/` opens the picker with focus in its box; in a text box `/` types a slash; Cmd+K or Ctrl+K opens it from anywhere.
- [ ] Typing three letters of a session name leaves that session on top with the letters marked; Enter opens its page; Shift+Enter opens its peek.
- [ ] `w` then Space shows only sessions that wait on Ryan, with a chip; Backspace removes it; the same for `k` and `i`.
- [ ] Esc with the picker open over a peek closes the picker only; a second Esc closes the peek. Enter on a row closes both and goes there.
- [ ] A session that starts to wait while the picker is open moves to the Waiting group without a reload.
- [ ] Each state in the list above has a LiveView test.
- [ ] The picker keeps focus inside while open and gives it back when it closes.
- [ ] The `?` list shows `/`.
- [ ] `verify ui` of the picker (empty box, results, no results, chip on) at 1440 and 820, light and dark.
