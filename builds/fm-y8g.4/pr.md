## Summary

Fourth ticket of the epic "a CLI that tells the truth". Stacked on the token results pull request. Ryan chose non-zero exit codes on a card.

| Code | Card commands (ask, ask update, withdraw, card-reply, answer, epic events) | `foreman wait` |
|---|---|---|
| 0 | saved, queued | a final state (answered, done, declined, withdrawn, wrong question, failed, superseded) |
| 2 | usage | usage |
| 3 | out_of_order | out_of_order |
| 4 | refused | the id is still not found after 60 s |
| 5 | unknown (sent, no answer) | |
| 6 | not_saved | |
| 7 | token_missing, token_rejected | the same |
| 8 | too_large | the same |
| 9 | | still pending at the timeout |
| 10 | unavailable | no poll got an answer |

`wait` for an id the board does not have yet says `not_found_yet` and keeps polling for the first 60 s. `wait --any` exits 0 when one id has a final state. Stage events, session commands and other reads keep their codes.

## Evidence

- **Before:** `ask` and `wait` exit 0 for every result.
  **After:** one CLI case per kind and command (`test/foreman/cli_results_test.exs:318`), wait cases in `test/foreman/cli_wait_exit_test.exs`, and the built CLI against loopback sockets for saved, refused and pending at the timeout.
- 196 touched tests pass. Full suite: 1822 tests, the same 27 failures as the base (`builds/fm-y8g.4/report.md`).

## Merge Danger

**Door:** one-way after the CLI is installed (the codes do not change after release)

**Blast Radius:** agents

Scripts and skills that assume exit 0 from `ask` or `wait` break when this CLI is installed. Five acceptance scripts in `tools/` are updated here. The skills repo changes in its own ticket; install the CLI together with that change.
