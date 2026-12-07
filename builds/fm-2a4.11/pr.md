## Summary

Three small display fixes that follow the sessions work.

- **Done badge contrast:** in the light theme the Done badge text was 4.32:1 against its background. It is now 4.55:1, with the same hue and a little less lightness. Dark does not change, and no other badge changes.
- **Time hover:** the shared relative time ("2 min ago") had a raw ISO string as hover title. It is now the full human time in the board timezone ("Monday, December 7, 2026 at 09:04 CST"). The `datetime` attribute stays ISO. The format moved to the time module with unchanged output.
- **Live line on the session page:** "Live · updated ..." used the register time only, so a Pi build whose screen changed all the time read "updated 45 min ago". It now uses the newest of the last report, the last stored screen change and the last seen time. No new write.

Known limit: the stored screen change is written only when the status changes, so the Live line can still lag in a long working stretch.

## Evidence

- Contrast measured headless before and after, tree and grid, light and dark; `verify ui` has no contrast warning on Sessions after the change.
- Base and fix screenshots are identical in dark; in light only the Done badges differ.
- New tests for the hover title (three input types) and the Live line (report only, screen change only, both).
- Web tests pass in my own run on the tree merged with main (634 tests). Full suite: no new failures against the base.
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One CSS rule, one class on the Done badge, a title attribute on the shared timestamp, and a read-only choice of time on one line.
