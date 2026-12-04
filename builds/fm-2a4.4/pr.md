## Summary

Third and fourth tickets of the epic "sessions attention": the board knows what Ryan has seen, and shows Done for a finished turn he has not looked at.

```mermaid
stateDiagram-v2
  [*] --> Working
  Working --> Done: the turn ends (Working to Idle) and Ryan has not seen it
  Working --> Idle: the turn ends while Ryan looks at the pane
  Done --> Idle: seen (the pane in front, the session page or its output, a peek for 2 s, or Mark as seen)
  Idle --> Done: Mark as not seen
  Done --> Working: a new turn starts
```

- **Seen:** the monitor reads the tmux clients one time per socket per tick and stores `seen_at` when a session's pane is in front. In the browser, 2 s of the session page, its output tab or a peek in a visible, focused tab counts as seeing.
- **Done:** a green badge with "finished <time> ago", a Done strip at the top of Sessions with a Peek button per card, "N done" on a folded coordinator, and Mark as seen / Mark as not seen on each row. A Done row keeps its finish line and has no evidence suffix.
- **Row actions:** four fixed slots in one column (seen, pin, peek, focus terminal) in the tree, the pinned group and the grid. Below 600 px the grid is one column.
- Done strip cards are key rows, so `j` and `k` walk them.
- Fix found on the way: a rule card that closes in the same tick no longer records a false finish.
- Migrations: `seen_at`, `finished_at` and `finish_phase` on a session row. Reversible.

## Evidence

- **Before:** an idle session looked the same whether Ryan had read its result or not. **After:** screenshots of the tree and grid at 1440, 820 and 390, light and dark, inspected; a browser probe shows a peek clears Done at 2,075 ms and not at 1.2 s.
- tmux cost per tick: one more `list-clients` per socket; capture counts are unchanged (monitor command-count tests).
- 592 web, keys, panel and monitor tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Run the migrations before the new monitor runs. The monitor writes the three new columns on every finished turn.
