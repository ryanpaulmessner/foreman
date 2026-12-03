# fm-y8g.2 report

Implemented in `feat/cli-confirm`, without commits, deployment, or CLI installation. Reviewed against `82c9e5065fae30e4684efb9575cfa2b3e964e6ed`.

## Changed

- `lib/foreman/delivery_machine.ex` adds `confirming`, its guarded timeout transition, and `budget_ended`.
- `lib/foreman/cli_transport.ex` confirms only group A. Every resend uses the original request envelope and request ID. A later connection failure cannot turn an earlier timeout into `not_saved`.
- Delivery has a 40-second deadline from an injected monotonic clock. After review round 2, HTTP reply limits grow from 2 to 4, 8, and 16 seconds, then use the remaining budget. Each delivery sends at most five requests. Immediate failures have a 100 ms minimum retry interval. Confirmation reserves 1.5 seconds for spooling and 50 ms for returning the result. Blocked HTTP and spool workers are stopped at their limits.
- The spool connection stays linked to its bounded worker so cancellation does not leave that connection running. Spool exits after a timeout still return `unknown`.
- Group B, group C, successful read output, exit codes, and the `warning` alias remain unchanged. `classify/1` is unchanged for the parallel status-results ticket.
- Regenerated `docs/machines/delivery_machine.md`.

## Acceptance evidence

Paths are relative to this worktree.

| Ticket check | Evidence |
| --- | --- |
| Ask answers after five seconds, ends saved, runs once | `test/foreman/cli_confirmation_test.exs:5` uses a fake clock and receipt-backed fake board, checks saved, one execution, and identical envelopes. `test/foreman/cli_confirmation_endpoint_test.exs:33` proves plain CLI stdout contains the card ID after the first endpoint response is lost. |
| Board saves but never answers, ends unknown near 40 seconds, same ID in spool and every send | `test/foreman/cli_confirmation_test.exs:39` checks both spool outcomes, the original envelope, elapsed budget, and wait hint. The real endpoint plus spool replay makes one card at `test/foreman/cli_confirmation_endpoint_test.exs:33`. |
| Second-send refusal retains its reason | `test/foreman/cli_confirmation_test.exs:70` checks 422 with `try_it_missing` and `missing`, plus 200, 409, and 404. |
| review_ui with 6 MB video on a loaded scratch board never says not_saved | `test/foreman/cli_confirmation_endpoint_test.exs:145` runs a loopback Bandit test endpoint, delays the first response, and starts four supervised CPU workers. It checks saved, one card, and one receipt. The external-media run used a generated 6,305,205-byte WebM. See `evidence/video.log` and `evidence/video-details.json`. The normal suite uses a six MB WebM-signature fixture. |
| Slow progress keeps its old limit | `test/foreman/cli_confirmation_test.exs:127` checks the progress envelope sends once and uses 2,000 ms. The unchanged built-escript real-socket test at `test/foreman/cli_transport_test.exs:28` passes. |
| No delivery exceeds its budget | `test/foreman/cli_confirmation_test.exs:39`, `:117`, and `:181` cover repeated timeouts, immediate 503 replies, and blocked HTTP plus spool workers. The cancellation test advances the clock by 38 seconds, then checks the remaining two-second wall-time bound and both workers' DOWN messages. No test sleeps for 40 seconds. |

Machine transitions and invalid events are checked in `test/foreman/delivery_machine_test.exs:4`, `:25`, and `:30`. The generated-doc suite passes. Other confirmed envelopes are covered at `test/foreman/cli_confirmation_test.exs:156`. Existing read and exit-code contracts remain checked at `test/foreman/cli_results_test.exs:118` and `:259`.

## Receipt behavior by board answer

- **200:** a repeat returns the stored success body. The CLI returns `saved`. The endpoint test also proves that replay creates no second card.
- **409:** a repeat returns the stored conflict body, including stage and allowed events. The transport returns `out_of_order` with the existing code.
- **422:** a repeat returns the stored refusal body. The transport returns `refused` with the reason and fields.
- **404:** no receipt is stored. A repeat runs the command again. The test first withdraws a missing card, then creates that card and repeats the same withdrawal envelope successfully.
- **503:** the transport treats the answer as inconclusive and confirms again. Repeated 503 replies end `unknown` within the budget. A 503 followed by a working endpoint produces one card. The board's unchanged receipt exclusion is `lib/foreman/agent_commands.ex:34`. No current command branch directly returns 503, so the HTTP test injects that response before the endpoint rather than claiming to exercise a nonexistent command branch.

Stored-status endpoint tests are at `test/foreman/cli_confirmation_endpoint_test.exs:81`; the 404 test is at `:96`, and the 503 recovery test is at `:123`. Transport status tests are at `test/foreman/cli_confirmation_test.exs:70` and `:117`.

## Round 1 verification

All Mix runs used this worktree, `MIX_TEST_PARTITION=cli-confirm`, `TMPDIR=/private/tmp/cli-confirm/`, and PATH without Pi shims. OTP is 29. There is no `.tool-versions`. Created and migrated only the isolated test database.

Final results:

```text
Focused suites: 167 tests, 0 failures
Full suite: 5 properties, 1760 tests, 27 failures
Baseline: 5 properties, 1707 tests, 27 failures
Python checks: 24 tests, OK
Formatting: passed
Git diff whitespace check: passed
mix precommit: Repository hygiene failed: %{operator_path: 1}
```

The focused command was:

```sh
mix test test/foreman/{cli_confirmation,cli_confirmation_endpoint,delivery_machine,cli_results,cli_transport,request_api,fsm_docs}_test.exs --max-cases 4
```

The full-suite failure names compare equal with `comm`. `evidence/test-comparison.txt` is empty. An earlier run had one extra CLITransportTest failure; its isolated rerun passed. CoordinatorIntegrationTest and PaneEnvironmentTest also passed in their isolated rerun.

`mix precommit --max-cases 4` stops at the existing hygiene finding. The same hygiene function scanned the named base's git blobs and found the same single violation. This is a base-content comparison, not a claimed precommit run from another checkout. `evidence/gate-comparison.txt` is empty. The formatter, Python checks, and full Elixir suite hidden behind that early stop ran separately. Compilation with warnings as errors passed before the hygiene stop.

Failing-first logs are `machine-red.log`, `transitions-red.log`, `transport-red.log`, and `spool-red.log` under `evidence/`. A mutation that returned `not_saved` after a timeout and failed spool write caused five failures. It was restored before the final runs. Additional matrix and endpoint cases verify existing receipt behavior rather than claiming new failing-first evidence.

## Reviews

Ran Standards, Spec, and Risk sequentially, without subagents. Detailed notes are in `evidence/review-standards.md`, `review-spec.md`, and `review-risk.md`.

- Standards found one minor issue: repeated timing literals and an explanatory comment. Replaced them with named budget constants. No remaining Critical or Important findings.
- Spec found no remaining gap in fm-y8g.2. The spool-exit failure found during implementation is fixed and tested. Later token kinds, exit codes, help, and live-board acceptance remain outside this ticket.
- Risk proved same-envelope replay through the running scratch endpoint and receipt table. Checked Finch and NimblePool caller cancellation, bounded worker cleanup, read output, and the existing exit-code matrix. No remaining Critical or Important findings.

The final focused and full-suite gates ran after the fixes and mutation restoration.

## Open and not verified

The 27 baseline failures and the existing hygiene violation remain. Their exact names are in `evidence/base-failures` and `evidence/final-failures`. No new tickets were created or closed.

No live-board load check, global CLI install, deployment, browser check, or change to another worktree was performed. The scratch load test uses four controlled CPU workers, not a claim about the live machine's load average. The epic's later live-board acceptance remains for the coordinator.

The best-effort report sender returned `foreman and spool unavailable; event not saved; agent may continue`. This report is saved on disk, but its board update is unconfirmed.

## Round 2

Fixed the coordinator's Important Risk finding. Same-ID requests do not create duplicate cards, but each concurrent request can hold a database connection while waiting for the receipt lock. My first risk review checked duplicate effects and client cancellation but missed those server-side connections.

`CLITransport` now sends at most five HTTP requests per group A delivery. The reply limits are 2, 4, 8, and 16 seconds, then the remaining total budget less the existing 1.5-second spool reserve and 50 ms return reserve. Each attempt is also clipped to the remaining budget. A board that never answers receives sends at approximately 0, 2, 6, 14, and 30 seconds. The fifth attempt can wait about 8.45 seconds before spooling.

Immediate inconclusive failures count toward the same cap. Attempts start at least 100 ms apart, including a first 503 or timeout. Once the fifth attempt fails, the existing `budget_ended` transition starts spooling immediately, without waiting out unused time. The HTTP client's actual `receive_timeout` grows along with the worker limit. The module doc records this schedule. No machine transitions, receipt behavior, IDs, exit codes, or group B/C behavior changed in this round.

Test-first evidence:

- `evidence/r2-red.log` records six failures before the schedule change. The never-answering fake board exceeded five requests; the late-answer and immediate-failure checks also failed.
- `test/foreman/cli_confirmation_test.exs:5` checks replies at 5 and 20 seconds, with two and four sends respectively, one execution, and identical request envelopes.
- `test/foreman/cli_confirmation_test.exs:43` checks both spool outcomes and the exact five limits `[2000, 4000, 8000, 16000, 8450]` within 40 seconds.
- `test/foreman/cli_confirmation_test.exs:122` checks immediate 503 replies and connection refusal after the first send. Both send at `[0, 100, 200, 300, 400]` ms and end immediately after the fifth failure.
- `test/foreman/cli_confirmation_endpoint_test.exs:33` checks the real Req options at its adapter boundary. Leaving `receive_timeout` at 2 seconds failed this test in `evidence/r2-http-red.log`.

The requested focused command passed 170 tests. The full suite reported 5 properties, 1763 tests, and the same 27 baseline failures. `comm` output is empty in `evidence/r2-comparison.txt`. Formatting and `git diff --check` passed. `mix precommit --max-cases 4` again stopped at the unchanged `%{operator_path: 1}` hygiene finding; `evidence/r2-gate-comparison.txt` is empty. Logs are `r2-focused.log`, `r2-full.log`, `r2-format.log`, and `r2-precommit.log`.

Review follow-up: the schedule is finite, both HTTP timeout layers receive the growing limit, and exhaustion still uses the declared machine's `budget_ended` event. The new tests catch the original unbounded retry count and the subtler fixed HTTP receive timeout. No remaining finding in this correction.

Lesson for coordinator tracking: I treated same-ID retries as cheap because they avoid duplicate effects. The board still allocates a connection per waiting request. The existing lesson `fm-nqk` covers duplicate asks under load, but not this connection cost. The read-only hook and feedback search found no matching check. No lesson ticket was created because ticket creation remains reserved for the coordinator.

```text
check: better API with regression tests, lib/foreman/cli_transport.ex and test/foreman/cli_confirmation_test.exs
blocks: a 2,000 ms limit on every retry, allowing about 19 concurrent copies of one slow request
passes: a board answering after 20 seconds returns saved with one execution and four sends
build state: built, with failing-first evidence in evidence/r2-red.log
```

The round-2 report sender returned `stage: reported`.
