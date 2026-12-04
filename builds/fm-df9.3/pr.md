## Summary

Third ticket of the epic "sessions navigation": keyboard keys for the board.

| Key | Does |
|---|---|
| `j` / `k` | Moves a highlight down / up through the rows on Sessions (tree and grid) and Needs you, in the order drawn |
| `Enter` | Opens the highlighted row (the session page, or the card) |
| `Space` | Opens the highlighted session's peek |
| `n` | Goes to the next pending card, in Needs you's order, and wraps |
| `g` then `n` `s` `a` `i` `w` `p` | Goes to Needs you, Sessions, Answers, Initiatives, This week, Pull requests |
| `?` | Shows the list of keys |
| `Esc` | Closes the panel on top, and nothing else |

- The key table is one declared list on the board side (`Foreman.Keys`). The browser handler and the `?` list both read it, and a test fails when they differ.
- Keys do nothing while a text box, select or editable area has focus (Esc is the exception), or while Ctrl, Alt or Cmd is down. Enter and Space on a focused button or link do that control's own action.
- The panel machine gains the key list, alone and over a peek. The Needs you document panel now takes part in the same Esc order.
- Not in this PR: the picker (`/`) and Done sessions in `n`.

## Evidence

- **Before:** the board had no keys. **After:** a browser script with real key presses passes 13 groups on the preview (rows, text boxes, modifier keys, Esc order with the document panel, the request drawer and a ticket sheet, focus return).
- 413 tests pass on the merged tree in my own run (keys, panels, all LiveView tests, card questions). Full suite: the same 27 failures as main.
- Screenshots of the highlight and the key list at 1440, 820 and 390, light and dark, were inspected.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

No migration. The key handler listens on every page; its guard for text boxes is the part to watch.
