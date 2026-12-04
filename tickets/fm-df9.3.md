---
id: fm-df9.3
title: "Keyboard keys for the board: move, open, go to a page, and a list of the keys"
type: task
status: closed
priority: 2
parent: fm-df9
blocked_by: ["fm-df9.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged as PR 60 (ebae262); try-it answered Works 2026-12-04"
---

Spec: `docs/specs/sessions-navigation.md`. Design pack: `docs/specs/sessions-navigation.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## What to build

One key table on the board side and one small key handler in the page script that applies it. Keys act only when no text box, select or editable area has focus and no Ctrl, Alt or Cmd key is down. Esc is the one key that also works from inside a text box.

| Key | Where | Does |
|---|---|---|
| `j` / `k` | Sessions (tree and grid), Needs you | Moves the highlight down / up in the order on screen (folded rows and hidden groups are skipped) |
| `Enter` | A highlighted row | Opens the session page, or the card |
| `Space` | A highlighted session row | Opens its peek |
| `n` | All pages | Goes to the next pending card in Needs you's own order, starting after the open card; after the last card, the first again |
| `g` then `n` `s` `a` `i` `w` `p` | All pages | Goes to Needs you, Sessions, Answers, Initiatives, This week, Pull requests |
| `?` | All pages | Shows the list of keys |
| `Esc` | All pages | Closes the panel on top |

The highlight is a 2 px outline in the primary colour on one row; it starts on the first row when `j` is pressed, and closing a panel leaves it where it was. The key list ("Keys", two columns, "Esc closes this. Keys do nothing while you type in a box.") is made from the same table as the handler. Add the "key list open" states to the panel machine.

Esc order: one Esc closes one thing, the one on top. The component library's sheets (the request drawer, the ticket sheets) keep their own handling and go first when one is open. The Needs you document panel, which listens for every Esc on the page today, changes to take part in the same order.

`/` (the picker) and the Done part of `n` are later tickets. Covers decision 2.

## State (from the design pack; this ticket adds s1 and s4)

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

## Acceptance

- [ ] The key table has an Elixir test, and a test fails when a key is in the handler's table and not in the `?` list.
- [ ] `j` and `k` move the highlight through the Sessions tree and grid and the Needs you list in the order drawn and skip folded rows; Enter opens; Space opens the peek.
- [ ] With the cursor in a card's text box and in Send message, `j`, `n`, `g` and `?` type their letter and do nothing else.
- [ ] `n` with two pending cards opens the first, then the second, then the first; with no cards it does nothing.
- [ ] Each `g` key goes to its page and closes an open peek.
- [ ] `?` opens the key list, also over a peek; Esc or `?` closes it and leaves the peek.
- [ ] On Needs you with the document panel open and a peek over it, one Esc closes the peek; a second Esc closes the document panel. With the request drawer open, Esc closes the drawer only.
- [ ] A key with Ctrl, Alt or Cmd down does nothing (the browser's own shortcut works).
- [ ] `verify ui` of the highlight and the key list at 1440 and 820, light and dark.
