## Summary

Two small fixes in the epic "sessions attention", for the strips at the top of Sessions.

- **Waiting cards at phone width:** a card in "Waiting on you" cut its text ("build-the-…"). At 600 px and below the Waiting cards now start below the Tree/Grid switch and wrap their text, with the same rule as the Done cards. One shared rule covers both strips.
- **Hover texts:** a card name in either strip has its full name on hover. The Done finish time has a full human time on hover ("Monday, December 7, 2026 at 09:04 CST"); it was a raw ISO string.
- No copy change. Desktop and tablet do not change.

## Evidence

- **Before:** at 390x844 all four Waiting cards were cut, light and dark. **After:** a headless check finds no cut text and no overlap in either strip.
- Desktop (1440) and tablet (820): 8 before and after image pairs are identical, byte for byte.
- A new LiveView test covers the three hover titles. LiveView tests pass in my own run on the tree merged with main (511 tests). Full suite: no new failures against the base.
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

A phone-width CSS rule, title attributes, and one helper extracted with unchanged output.
