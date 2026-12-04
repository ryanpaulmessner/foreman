## Summary

Fourth ticket of the epic "a session status you can trust": the status line shows its evidence.

| Signal | Second line |
|---|---|
| A prompt rule matched | `Permission prompt · 2 min ago · seen on screen` (or `Question · …`) |
| The screen, working or idle | `[Round N ·] for 2 min · screen` |
| A report from the agent | `for 2 min · reported by the agent` |
| The activity rule | `output 2 min ago · activity rule` |
| The pane cannot be read | `Status from 2 min ago. The board cannot read this pane now.` |
| Ended session | no evidence part |

- One function makes the line for the Sessions tree, pinned rows, grid cards, the session page and the peek header. Snooze time, the review handoff and the open-card count stay ahead of the evidence.
- Idle has a neutral fill. When the line wraps, the badge stays first.
- The page of a session whose open card is rule-made says "It shows a permission dialog." (or "It asks a question with options.") and "Answer it in the terminal. The board does not type this answer.", with one Focus terminal button and no "Answer on the card". Hook cards are unchanged.
- New read command `foreman session explain <name> [--json]`: the stored status, the signal and its order, the rule, the pane title and the screen lines that rule reads now. It writes nothing and is not queued when the board is down.

## Evidence

- **Before:** the second line gave a time only, and Idle had no fill. **After:** every live row ends with its signal (screenshots at 1440, 820 and 390, light and dark, inspected).
- 545 web, keys and explain tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

No migration. `session explain` is a pure read: a test compares the whole session row and the receipt count before and after.
