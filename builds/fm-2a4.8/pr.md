## Summary

A bug fix in the epic "sessions attention": at phone width a card in the Done strip on Sessions cut its text ("finished 2…").

- **Cause:** the Done cards sat beside the floated Tree/Grid switch, so each card had 68 px for a line.
- **Fix, at 600 px and below only:** the Done cards start below the switch and use the full width, and a card's name and finish time wrap.
- No new element, no copy change. Desktop and tablet do not change.

## Evidence

- **Before:** at 390x844 every card line was cut (10 of 10 with five cards). **After:** a headless check finds no cut text and no overlap, light and dark; "finished 2 min ago" shows in full.
- Desktop (1440) and tablet (820): 8 before and after image pairs are identical, pixel for pixel.
- `verify ui` at 1440, 820 and 390, light and dark, with one card and with five: clean.
- Done strip tests pass in my own run. Full suite: no new failures against the base.
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Two CSS rules inside a phone-width media query and one class on the Done grid.
