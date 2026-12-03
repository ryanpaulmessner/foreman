## Summary

Part of fm-y8g (a CLI that tells the truth), ticket fm-y8g.1.

```mermaid
stateDiagram-v2
  [*] --> sending
  sending --> finished: accepted / saved
  sending --> finished: refused / refused
  sending --> finished: conflict / out_of_order
  sending --> finished: not_queued / unavailable
  sending --> spooling_not_reached: not_sent
  sending --> spooling_after_timeout: timed_out
  spooling_not_reached --> finished: spool ok / queued
  spooling_not_reached --> finished: spool failed / not_saved
  spooling_after_timeout --> finished: spool ok or failed / unknown
```

- The old `unavailable` event is now `not_sent` (no bytes left the CLI) or `timed_out` (sent, no answer).
- Every result that is not a plain success has `kind`, `message`, `hint`, and `request_id` for writes. The old `warning` key stays. Without `--json`, `error:` and `hint:` go to stderr.
- A successful read (`show`, `ls`, `wait`) has no `kind`.
- No exit code changes.

## Evidence

- **Before:** a reply timeout with a failed spool write printed "foreman and spool unavailable; event not saved" while the board had saved the event.
  **After:** it ends `unknown` with the hint `foreman wait <id>`. A built CLI against a real socket that takes the request and never answers proves it (`test/foreman/cli_transport_test.exs`).
- 139 touched tests pass. Full suite: 1707 tests, the same 27 failures as the base (`builds/fm-y8g.1/report.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** agents

Plain-text failures move from stdout to stderr with new wording. Skills that read the `warning` key or exit codes are not affected. The installed CLI changes only when Ryan installs it.
