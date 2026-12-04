## Summary

Fifth ticket of the epic "sessions navigation": Done sessions in the `n` key, the picker and the peek.

| Where | What is new |
|---|---|
| `n` | After the last pending card it goes to the Done sessions, one by one, on the Sessions page with the peek open; then to the first card again |
| Picker | A Done group between Waiting on you and Working, and the `d` then `Space` chip |
| Peek | A peek shown for 2 s in a focused, visible tab counts as seeing the session, so its Done mark clears |
| `?` list | The `n` row reads "Next card, then Done sessions", and a new part lists the picker's `w` `d` `k` `i` filters |

- **The `n` order is one pure function:** the pending cards in the order of Needs you, then the Done sessions in the order of the Sessions page. With a peek open, `n` goes on from that session's place, also when its Done mark has just cleared.
- **A fix on the way:** `n` used a card order that could differ from Needs you when one ticket's cards were not next to each other. It now uses the same order.
- **The picker's filter rows and the `?` list read one list,** so they cannot differ. A Done session leaves the Idle group.
- **A chip key typed right after `/`,** before the box has focus, now sets the chip and is not put in the box as text.
- **The seen rule is not new code:** the peek already ran the session page's 2 s rule. This ticket adds tests and browser checks for the path through `n`.
- No machine change and no migration.

## Evidence

- **Before:** `n` went through cards only, and a Done session sat in the picker's Idle group. **After:** in a headless browser with real key presses, `n` went card, card, three Done sessions, then the first card again; a focused peek cleared the Done mark at about 2.3 s; a peek closed at 1.2 s left it.
- Headless browser check: 12 of 12 groups, three runs in a row. The background-tab and hidden-tab groups set focus and visibility in the page, so they prove the board's side of the rule only.
- Pure tests for the order; LiveView tests for each key, the group, the chip and the `?` list; drift tests fail when the filter rows leave out `d`.
- 651 web, picker and key tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Pages checked at 1440, 820 and 390, light and dark.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

A page-only change. The seen time is written only by the existing rule. The part to watch: each `n` press reads the Sessions page's row list one time.
