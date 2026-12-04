## Summary

Fifth ticket of the epic "sessions attention": snooze a session until a set time.

```mermaid
stateDiagram-v2
  w: Working
  i: Idle
  d: Done (not seen)
  q: Waiting on you
  s: Snoozed
  w --> s: you snooze it
  i --> s: you snooze it
  d --> s: you snooze it
  s --> q: the agent asks you (early wake)
  s --> w: the time comes, or you press Wake (it shows its real state)
```

- **The action:** a clock button on a Working, Done or Idle session row, in Tree and Grid, with 1 hour, Tonight and Tomorrow. A session that waits on you has no Snooze; you snooze its card.
- **While snoozed:** the session leaves the tree, shows no Done mark and is not in the Done count. It shows in a folded "Snoozed <n>" group under the tree with its name, "until <time>" and Wake.
- **The rule that holds above all:** a session that waits on you is never hidden. A snoozed session wakes in the same database step that moves it to waiting (a card, a permission prompt, a usage limit). Two more guards stand behind that: the board tick wakes a snoozed session that already waits, and the tree never hides a row labelled Waiting on you.
- **Wake:** at its time, by Wake, or early as above. A session that finished while snoozed is Done when it wakes. A session that ends closes its snooze.
- **Reuse:** the snooze table, machine, times, tick and menu of the card snooze, with the session subject type. No new table, no migration, no machine change.
- A snoozed coordinator with builds on screen stays in the tree as their parent row, without a Done mark (Ryan's answer "Keep as parent").
- A snoozed Done session is not a target of the `n` key and is not in the picker's Done group.
- Rows now have five action slots. At phone width the tree shows them as two rows of three.

## Evidence

- **Before:** no way to put a session out of sight. **After:** in a real browser, a Working, a Done and an Idle session each went to the Snoozed group; Wake brought the Done one back as Done; a snoozed session that started to wait came back 31 ms after the event.
- Tests for each rule: refused for a waiting session, wake at the time with a fake clock, early wake for each cause inside the same transaction, a board restart keeps the snoozes and wakes the ones whose time passed, and no second write to the session row in the status tick.
- 693 web, snooze, picker and queue tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Pages checked at 1440, 820 and 390, light and dark, Tree and Grid, before and after.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This hides sessions from the page that shows what waits. The part to watch: a snoozed session that waits on you must come back at once; three guards cover that. The 3 s board tick locks only the session snoozes that are due or whose session waits or ended.
