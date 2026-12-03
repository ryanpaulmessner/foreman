## Summary

First ticket of the epic "sessions navigation". The steps that read a pane's live output move out of the session page into one shared helper, so a second page process (the peek panel, next ticket) can use them.

```text
before   SessionLive: PaneReader machine + its own timer, tmux capture, save of the last screen
after    ForemanWeb.PaneReader: the timer, capture and save, run in the caller's LiveView process
         SessionLive: calls the helper (10 lines in, 77 out); template unchanged
```

The `Foreman.PaneReader` machine does not change. Regular polling stays at one read per second; reopen and retry still read at once (Ryan chose "Keep existing behavior" on a card).

## Evidence

- **Before and after:** the existing output tab tests pass with no edit. Screenshots of the output tab at 1440 and 820, light and dark, show the same page.
- A second test page proves: a reader runs only while shown and visible and stops within 2 s; two readers on two panes do not affect each other; the last screen is saved on hide and on close (removing the save step fails both tests).
- 38 touched tests pass. Full suite: the same 27 failures as the base (`builds/fm-df9.1/report.md`).
- Ryan answered the try-it card "Works" on 2026-12-03.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Every session page's output tab runs through the moved code. No schema change.
