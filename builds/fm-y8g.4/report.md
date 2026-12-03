# fm-y8g.4 report

Implemented in `feat/cli-exit`, against `387376c13d46d61c229f04b17c0cf58e7dee7d8e`. No commits, CLI installation, deployment, or live-board tests.

## Changed

- `lib/foreman/cli.ex:196` applies the new codes at the CLI boundary. Group B, group C, and other reads retain their codes. The transport's internal tuple remains compatible with its existing callers.
- `lib/foreman/cli_transport.ex:104` exposes the existing confirmed-command classification so delivery and exit policy use the same command group.
- `lib/foreman/request_wait.ex:7` declares `not_found_yet`. Missing IDs keep polling during the first 60 seconds of the call. Expiry is checked on both responses and the timeout event. A shorter timeout returns 9 and preserves the ID in the hint.
- `wait --any` retains its existing parser and now gives a final state precedence over a missing sibling. Pending snapshots survive outages. A declined card exits 0.
- Plain refused and out-of-order asks retain the request ID without losing readable lint reasons or standing-answer JSON. Unreadable input files return usage code 2.
- Regenerated `docs/machines/request_wait.md`. Updated current CLI documentation and five acceptance-script callers.

## Codes and tests

The matrix at `test/foreman/cli_results_test.exs:318` covers each group A command, every epic event, group B, representative group C commands, and all overlay reads. It checks actual CLI return values and JSON, not a standalone mapping function. Usage checks include flags before the verb. The unavailable fallback uses an injected clock failure before any HTTP call.

| Kind | Group A code | Wait code | Evidence |
| --- | --- | --- | --- |
| saved | 0 | 0 for a final state | Matrix at `cli_results_test.exs:386`; finals at `cli_wait_exit_test.exs:6` |
| queued | 0 | Not produced by a read | Matrix at `cli_results_test.exs:386`; the same connection failure gives wait unavailable |
| usage | 2 | 2 | Matrix at `cli_results_test.exs:360` |
| out_of_order | 3 | 3 | Matrix at `cli_results_test.exs:386`, including ask HTTP 409 |
| refused | 4 | 4 | Matrix at `cli_results_test.exs:386`; missing-ID expiry at `cli_wait_exit_test.exs:22` and `:73` |
| unknown | 5 | Not produced by a read | Matrix at `cli_results_test.exs:386`; a read timeout gives unavailable |
| not_saved | 6 | Not produced by a read | Matrix at `cli_results_test.exs:386`; reads never attempt a spool write |
| token_missing | 7 | 7 | Matrix at `cli_results_test.exs:386` |
| token_rejected | 7 | 7 | Matrix at `cli_results_test.exs:386`, both 401 and 403 |
| too_large | 8 | 8 | Matrix at `cli_results_test.exs:386`, HTTP 413 |
| still pending at timeout | Not a delivery kind | 9 | `cli_wait_exit_test.exs:6`; built executable at `cli_transport_test.exs:71` |
| not_found_yet at a shorter timeout | Not a delivery kind | 9 | `cli_wait_exit_test.exs:95`, both wait forms |
| unavailable | 10 | 10 | Fallback matrix at `cli_results_test.exs:360`; real failed read at `:287` |

All test paths in that table are under `test/foreman/`. Wait has no queued, unknown, or not_saved output because it never writes. The matrix verifies that these transport conditions instead return unavailable with code 10.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| One CLI case per result kind for group A | `test/foreman/cli_results_test.exs:318`, code table above |
| Declined wait exits 0, pending timeout exits 9 | `test/foreman/cli_wait_exit_test.exs:6` covers all seven final and three pending states |
| Wait started before replay returns the card when it lands within 60 seconds | `test/foreman/cli_wait_exit_test.exs:46` injects time and returns not_found, then the pending card at 30 seconds |
| report, commit, progress keep their codes when the board does not answer | Matrix at `test/foreman/cli_results_test.exs:318`; existing built progress timeout at `test/foreman/cli_transport_test.exs:28` |
| session register without a board is unavailable, does not spool, keeps its code | Matrix at `test/foreman/cli_results_test.exs:318`; its spool callback fails the test for reads and transient commands |
| Ask HTTP 409 exits 3 | Matrix at `test/foreman/cli_results_test.exs:386`; plain output and ID at `:486` |

Additional required checks:

- `--any` returns a declined result despite a missing sibling at `test/foreman/cli_wait_exit_test.exs:114`. Existing full-result and outage cases remain in `request_api_test.exs`.
- The machine's grace boundary and warning throttle are checked at `test/foreman/request_wait_machine_test.exs:5` and `:21`.
- The built escript uses scratch loopback sockets for saved, refused, and pending-timeout cases at `test/foreman/cli_transport_test.exs:71`.
- `test/foreman/fsm_docs_test.exs` checks the regenerated document against the machine.

## Caller audit

Searched `lib`, `bin`, `tools`, `test`, `docs`, `deploy`, and `priv`. There is no top-level `scripts` directory. These executable callers depended on the changed codes:

| Caller | Change |
| --- | --- |
| `tools/inbox-acceptance.cjs:10`, `:48` | Captures status and stdout separately; the pending wait expects 9. Final-answer waits still require 0 and inspect state. |
| `tools/merge-request-acceptance.cjs:16`, `:67` | Pending confirmation wait expects 9. Final merge outcomes still require 0. |
| `tools/push-acceptance.cjs:9`, `:58` | The expected epic-default-branch refusal requires 4. Accepted asks and final waits still require 0. |
| `tools/push-default-acceptance.cjs:9`, `:43` | Same explicit refusal handling. |
| `tools/openpr-acceptance.cjs:10`, `:41` | Only the snapshot-publication loop accepts 0 or 4, then checks `head_missing`. Code 5 stops the script instead of causing another ask. |
| `test/foreman/cli_results_test.exs` | Replaced the always-zero matrix and unknown/pending assertions with the approved codes. |
| `test/foreman/cli_token_results_test.exs` | CLI token and size assertions now expect 7 or 8. Transport-only assertions stay unchanged. |
| `test/foreman/request_api_test.exs` | Refusal, usage, pending timeout, and unavailable assertions use 4, 2, 9, and 10. Final-state assertions remain 0. |
| `test/foreman/open_pr_test.exs:294` | Unreadable body file now expects usage code 2. |

The other CLI test callers in `cli_transport_test.exs`, `cli_confirmation_endpoint_test.exs`, and `session_identity_cli_test.exs` expect successful asks or final waits. Their zero assertions remain valid and passed. New executable checks were added to `cli_transport_test.exs`.

No production `lib`, `bin`, `priv`, or `deploy` caller runs these commands and branches on their exit code. Production references print guidance or outcome links. Session-hook calls remain group C. Current advice changed in `docs/sessions/bb-cli.md:125`, `docs/sessions/fm-push.md:22`, and `docs/sessions/fm-openpr.md:20`. Historical briefs, specifications, and acceptance transcripts retain their original-release claims; decision 6 of cli-truth supersedes them.

`evidence/check-callers.cjs` loads the five shipped helper functions with an injected subprocess boundary. All preserve expected 0, 4, and 9 output and reject unexpected 5. JavaScript syntax checks also passed. No browser, GitHub, push, or merge acceptance script was run.

## Verification

All Mix commands ran in this worktree with `MIX_TEST_PARTITION=cli-exit`, `TMPDIR=/private/tmp/cli-exit/`, and Pi shims removed from PATH. OTP is 29. The repo has no `.tool-versions`. Created and migrated only the isolated test database.

Failing-first logs are `codes-red.log`, `wait-red.log`, `id-red.log`, `usage-red.log`, `grace-deadline-red.log`, and `warning-red.log` under `evidence/`. They cover the new codes, late arrival, --any precedence, retained ID, parser option ordering, exact expiry, and warning limit. The built-executable cases were added as integration coverage after the smaller tests. A later mutation restored code 0 for refusal and pending timeout: five tests failed, including the built executable. The mutation was removed before final gates.

Focused command:

```sh
mix test test/foreman/{cli_results,cli_wait_exit,request_wait_machine,cli_token_results,request_api,cli_transport,cli,answer_cli,cli_confirmation_endpoint,open_pr,fsm_docs,card_reply_cli,cli_confirmation,session_identity_cli,coordinator_cli}_test.exs --max-cases 4
```

Final results:

```text
Focused: 239 tests, 0 failures
Full baseline: 5 properties, 1812 tests, 27 failures
Full final: 5 properties, 1822 tests, 27 failures
comm -3 base-failures final-failures: empty
Python script checks: 24 tests, OK
Formatting, JavaScript syntax, caller helper checks, git diff --check: passed
mix precommit --max-cases 4:
** (Mix) Repository hygiene failed: %{operator_path: 1}
```

Precommit stops at the same hygiene violation as the named base. `base-hygiene.exs` checks every base git blob using the shipped hygiene function. This is a base-content comparison, not a claimed precommit run from another checkout. `gate-comparison.txt` is empty. Compilation with warnings as errors passed before that stop. The formatting, Python, and full-test steps behind it ran separately.

One intermediate full run had the known PaneEnvironmentTest flake. Its first isolated retry failed and its second passed. CoordinatorIntegrationTest and CLITransportTest also passed in the isolated check. The last full run has exactly the original 27 failures, without filtering. The full-suite logs retain existing platform errors and CLI diagnostic noise.

## Sequential reviews

Detailed notes are in `evidence/review-standards.md`, `review-spec.md`, and `review-risk.md`. Ran each axis in order, without subagents, against the requested base and uncommitted work.

- Standards found no remaining Critical or Important issue. Stateful changes use the declared machine.
- Spec review fixed expiry at the exact timeout, flags before the verb returning 0, missing plain request IDs, and the new state's warning-throttle bypass. The regression checks and final gate pass.
- Risk review fixed five acceptance-script callers and current documentation. The matrix, built executable, mutation, and helper checks prove the changed boundary. No remaining Critical or Important issue.

The final full suite and precommit ran again after review.

## Open and not verified

The 27 baseline failures and the existing hygiene violation remain open. The skills-repo migration remains sk-tw7. No tickets were created or closed.

No CLI installation, live-board load check, browser check, or remote-forge acceptance was performed. Those actions were outside this brief. The report and evidence are saved in the requested build folder.
