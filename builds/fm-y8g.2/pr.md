## Summary

Part of fm-y8g (a CLI that tells the truth), ticket fm-y8g.2. Stacked on the fm-y8g.1 PR.

```text
deliver(card command: ask, ask update, withdraw, card-reply, answer, epic event)
  send                         reply limit 2 s
  on no answer: send the SAME request id again
                               reply limits 4 s, 8 s, 16 s, then the rest
  at most 5 sends, 40 s total
  answer on any send           -> saved / refused / out_of_order
  no answer in the budget      -> write to the spool, end unknown
                                  hint: foreman wait <id>
```

The board already stores one receipt per request id and returns the stored result for a repeat, so a resend makes no second card. Stage events and reads keep the 2 s limit and are never resent.

## Evidence

- **Before:** an ask that the board answered after 5 s ended "not saved" or "spooled".
  **After:** it ends `saved` with one card (`test/foreman/cli_confirmation_endpoint_test.exs`, real endpoint in the test app, also with a 6 MB video).
- A board that never answers gets exactly 5 requests in 40 s (`test/foreman/cli_confirmation_test.exs:43`). The first version resent every 2 s; review cut that, because each waiting copy holds a board database connection.
- 129 touched tests pass. Full suite: 1763 tests, the same 27 failures as the base (`builds/fm-y8g.2/report.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** agents

A card command can now take up to 40 s to return when the board is slow (2 s before). Callers that wrap `foreman ask` in a short timeout will cut it off.
