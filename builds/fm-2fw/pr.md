## Summary

One test on `main` fails after two merges of 2026-12-03 that each passed alone.

```text
test/foreman/snoozes_test.exs:58   "CLI wait returns pending while snoozed and the answer after resolution"
  expected: foreman wait --timeout 0 exits 0 while the card is pending
  now:      it exits 9 (still pending at the timeout), by the exit codes work
  fix:      the test expects 9 for pending and 0 for the final state
```

No production code changes.

## Evidence

- **Before:** `mix test test/foreman/snoozes_test.exs` on main: 1 failure.
  **After:** 26 tests, 0 failures. Full suite on main with the fix: 2156 tests, 27 failures, the same 27 as before the day's work.

## Merge Danger

**Door:** two-way

**Blast Radius:** none
