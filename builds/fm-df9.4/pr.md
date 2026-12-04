## Summary

Fourth ticket of the epic "sessions navigation": the go-to picker.

| Key | Does |
|---|---|
| `/`, `Cmd+K`, `Ctrl+K` | Opens the picker, with focus in its box |
| Letters | Narrows the list to sessions, pending cards and pages that match, best match on top, with the matched letters marked |
| `Up` / `Down`, `Ctrl+P` / `Ctrl+N` | Moves the selected row |
| `Enter` | Opens the selected row (the session page, the card, or the page) |
| `Shift+Enter` | Opens the selected session's peek |
| `w` / `k` / `i` then `Space` | Shows only Waiting / Working / Idle sessions, as a chip; `Backspace` in an empty box removes it |
| `Esc` | Closes the picker and returns to what was open before |

- **Match and ranking** are one pure module. The typed letters must appear in order. A letter at a word start, or right after the letter before it, scores more. A match in the name scores more than a match in the ticket, branch or coordinator.
- **The list with an empty box:** Waiting, Working and Idle sessions, then cards in the order of Needs you, then pages.
- **One picker for all pages.** The picker is its own LiveView that the shared panels hook mounts, so a page has no picker code. It reads the list again on each board event and every 3 s while open, and keeps the selected row.
- **The panel machine** gains the picker, alone and over a peek. While the picker is on top, only Esc acts as a board key.
- The `?` list shows the three new keys from the same declared key table.
- **A bug fixed on the way:** Answers and Previews crashed on each board event, which closed an open peek there. Each page now ignores the event.
- Cmd+K and Ctrl+K do nothing while a text box has focus (the spec's rule for all keys but Esc).
- A Done session is in the Idle group with its green badge. A Done group and a `d` chip come in a later ticket.
- No migration.

## Evidence

- **Before:** `/` did nothing. **After:** in a real browser, `rbu` put "release-build" on top with `r` and `bu` marked; Enter opened its page; Shift+Enter opened its peek; each chip narrowed the list.
- Keys typed in the short time before the box has focus are kept and put in the box.
- Pure tests for match, ranking and order; LiveView tests for each key, each chip and every page.
- 585 web, picker and panel tests pass on the final tree in my own run.
- Pages checked at 1440, 820 and 390, light and dark.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

A page-only change: no data is written. The part to watch: the picker is a child LiveView on every page, with one list read every 3 s while it is open and none while it is closed.
