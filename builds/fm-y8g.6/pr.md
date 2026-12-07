## Summary

The outside check of the epic "a CLI that tells the truth", scratch-board half, and one bug fix it found.

- **`tools/ask-proof.py`:** sends 20 `foreman ask` calls in a row to a board, then counts this run's cards in the database, duplicates, and `not_saved` or "unavailable" results. It withdraws every card it made. It refuses the live port unless `--allow-live` is given.
- **Reply delay for scratch boards only:** a board can hold the reply of a write command after it has saved it, to act like the slow board of the old bugs. It is read in the dev environment only, and it stays off on port 4747 and on database `foreman_dev`, also when the variable is set by mistake.
- **Bug fixed:** `foreman wait <id>` without `--json` printed an empty `error:` line and an empty `hint:` line each time it read back a card, so a good wait looked like an error.

## Evidence

- Scratch board with every reply held 5 s: 20 asks, 20 cards, 0 duplicates, 0 `not_saved`, 0 "unavailable"; each ask ended `saved` after about 11 s.
- One case for each old failure: a 6 MB `review_ui --video` ask saved; a missing token gives `token_missing` and a wrong token `token_rejected` (exit 7); refusals give `refused` with their reason (exit 4).
- With no answer inside the CLI's 40 s budget: 3 asks ended `unknown` with a `foreman wait <id>` hint, and 3 cards exist, no duplicate.
- The guard: the real config evaluated with the variable set gives 0 ms for the live board's settings.
- CLI and controller tests pass in my own run on the tree merged with main (55 tests); Python script tests pass (32). Full suite: no new failures against the base.
- The run against the live board under load is not done yet; it follows the CLI install.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One call in the agent controller after each write command; it returns at once when the delay is not configured.
