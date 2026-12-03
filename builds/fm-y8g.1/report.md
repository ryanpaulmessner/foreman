# fm-y8g.1 report

Implemented in `feat/cli-results`, without commits or CLI installation. Base is `1c210e8d6eb33d00e1000f2750ae19977a26b2a2`.

## Changed

- `Foreman.DeliveryMachine` separates `not_sent` and `timed_out`, with distinct spool states. A failed spool write after a timeout returns `unknown`, never `not_saved`.
- Write results and unsuccessful reads have a named `kind`. Successful reads preserve the board's response without adding a delivery kind. Non-success results include `message`, `hint`, the compatibility `warning` alias, and a request ID for writes. Board refusal fields remain available.
- Plain failures print `error:` and `hint:` on stderr. Queued and uncertain writes retain their ID on stdout. Wait keeps JSON stdout. Coordinator and session-hook failures also have stderr diagnostics.
- Exit codes, request IDs, time limits, spool SQL, receipt storage, and the board API are unchanged. No retry was added.
- Regenerated `docs/machines/delivery_machine.md`.

## Acceptance evidence

Paths below are relative to this worktree.

| Acceptance | Evidence |
| --- | --- |
| Board down, spool up gives queued | `test/foreman/cli_results_test.exs:23`. Real Postgres coverage at `test/foreman/cli_transport_test.exs:202`. |
| Board down, spool down gives not_saved | `test/foreman/cli_results_test.exs:51`. Built escript coverage at `test/foreman/cli_transport_test.exs:267`. |
| Reply timeout gives unknown and wait hint, regardless of spool result | `test/foreman/cli_results_test.exs:58`. `test/foreman/cli_transport_test.exs:28` runs the built escript against a real loopback socket that receives POST bytes and never replies, with an unreachable database. |
| 422 gives refused with board reason and fields | `test/foreman/cli_results_test.exs:73`. Existing standing-answer and missing-field output tests at `test/foreman/request_api_test.exs:116` and `:284`. |
| 5xx counts as timed out | `test/foreman/cli_results_test.exs:100` tests 500 and 503. Closed connection coverage at `:111`. |
| Overlay show without board gives unavailable and never spools | `test/foreman/cli_results_test.exs:118`. Transient commands at `:132`; hook and wait at `:184` and `:201`. |
| JSON shape, warning alias, stderr lines | `test/foreman/cli_results_test.exs:150`, `:165`, `:221`, and the per-result assertions in the matrix at `:232`. |
| Existing exit codes | Matrix at `test/foreman/cli_results_test.exs:232` covers stage verbs, epic verbs, links, asks, ask update, withdrawal, card reply, answers, reads, registration, and notes. Coordinator exit 1 at `test/foreman/coordinator_cli_test.exs:6`, `:11`, `:27`; hook exit 0 at `test/foreman/cli_results_test.exs:184`. Existing successful capture coverage remains green in `test/foreman/session_captures_test.exs`. |
| Generated machine document | `docs/machines/delivery_machine.md:1`; generated with `mix foreman.fsm.docs Foreman.DeliveryMachine`, checked by `test/foreman/fsm_docs_test.exs`. |
| Test each machine transition and transport acceptance row | `test/foreman/delivery_machine_test.exs:4` and `:21`; fake HTTP and fake spool tests in `test/foreman/cli_results_test.exs`. |

Missing-token coverage at `test/foreman/cli_results_test.exs:42` proves that no HTTP request is made and the original request reaches the spool.

## Verification

All Mix commands ran in this worktree with `MIX_TEST_PARTITION=cli-results`, `TMPDIR=/private/tmp/cli-results/`, and Pi shims removed from PATH. OTP is 29; this repo has no `.tool-versions`. Created and migrated only the isolated test database.

- Before changes, `mix test --max-cases 4` reported 1670 tests, 5 properties, and 27 failures.
- Final `mix test --max-cases 4` reported 1704 tests, 5 properties, and the same 27 failures. `LC_ALL=C comm -3 base-failures final-failures` produced no output.
- Focused command passed 195 tests:

  ```sh
  mix test test/foreman/{cli_results,cli_transport,cli,answer_cli,request_api,fsm_docs,delivery_machine,coordinator_cli,session_identity_cli,open_pr,spool,session_hooks,session_captures}_test.exs --max-cases 4
  ```

- `mix precommit --max-cases 4` stops at the existing hygiene failure, `%{operator_path: 1}`. A scan of the base git tree with the hygiene pattern also finds one offending file. This base hygiene comparison is a content check, not a claimed earlier precommit run. The saved failure summaries compare equal with `comm`.
- Ran the checks hidden behind that early failure separately. Formatting passed. Python script tests passed, 24 tests. The full Elixir suite matched the baseline as above. Compilation with warnings as errors passed before hygiene stopped precommit.
- An intermediate full run hit CLITransportTest and PaneEnvironmentTest flakes. Isolated CLITransportTest passed; PaneEnvironmentTest passed on its second isolated run. CoordinatorIntegrationTest passed alone. Neither flake appears in the final full run.
- Mutation check changed the timeout-plus-spool-failure result to `not_saved`. Nine tests failed, including the real-socket escript test. Restored `unknown` before the final gate.
- Saved failing-first evidence for machine results, output shape, refusal details, coordinator diagnostics, hook diagnostics, and wait diagnostics. Some additional coverage exercised already-green behavior rather than producing a new failure.

Logs, failure lists, comparisons, and review notes are in `evidence/` beside this report. The final gate output is in `evidence/precommit-final.log`, `evidence/full-final.log`, and `evidence/comparison.txt`.

## Standards review

Reviewed the working-tree diff against the named base, including the new test files, using AGENTS.md and the house baseline. No remaining findings. Stateful decisions use the declared machine; classification and formatting remain stateless. No new dependencies or persistence changes.

Declined to judge unrelated base failures. Verdict: ready.

## Spec review

Fixed Important findings during implementation: refusal messages initially dropped the board's explanation; implicit-JSON wait and session hooks skipped stderr diagnostics; coordinator failures lacked the required prefixes. Tests cover the corrections.

No remaining Critical or Important findings. Confirmation retries, token-specific kinds, new exit codes, help generation, and late-card polling remain for later tickets. Verdict: ready.

## Risk review

The safety fact is that a received write cannot become `not_saved` because its reply and spool write fail. The built-escript socket test and mutation check prove this at executable-test level.

Fixed a compatibility issue where the new generic message field hid standing-answer and card-lint details in plain output. Their specific format clauses now precede the generic error formatter.

Checked callers, the Req error normalization, spool request identity, and existing API output tests. Ambiguous timeouts and closed connections conservatively give `unknown`; known connection-refused, DNS, and unreachable errors give `not_sent`. No HTTP resend exists in this change.

No remaining Critical or Important findings. Verdict: ready. The cheapest merge check is the delivery-machine, CLI-results, and CLI-transport suites.

## Open and not verified

The 27 baseline failures and the existing repository hygiene failure remain open. No new tickets were created or closed. No live-board load test, deployment, browser check, or global CLI change was performed, as required by the brief.

## Round 2

Both coordinator findings are fixed.

- Successful `show`, `ls`, and `wait` responses no longer receive `kind: saved`. Writes retain their kind, and failed reads retain `unavailable` or `refused`. `lib/foreman/cli_transport.ex:64` preserves successful read bodies. `lib/foreman/cli.ex:269` prevents spurious stderr errors for those bodies.
- Restored the existing wait response assertions in `test/foreman/request_api_test.exs`. The new regression cases at `test/foreman/cli_results_test.exs:123` check all three read commands, both with and without `--json`, including empty stderr. The exit-code matrix still checks successful writes and all failure kinds.
- Coordinator hints now distinguish missing tmux from an unavailable board. `lib/foreman/coordinator_cli.ex:38` says to start tmux before running the command. The unavailable case says to check the board at `FOREMAN_URL` and use an interactive shell. Exact output and unchanged exit 1 are tested in `test/foreman/coordinator_cli_test.exs:11`.

Test-first evidence: the changed assertions and new read tests failed before implementation, with 10 failures in `evidence/r2-red.log`. After the changes, the same focused command listed above passed 198 tests. The full suite reported 1707 tests, 5 properties, and 27 failures. `comm` against the original baseline produced no differences. Evidence is in `evidence/r2-focused.log`, `evidence/r2-full.log`, `evidence/r2-failures`, and the empty `evidence/r2-comparison.txt`.

Formatting and `git diff --check` passed. `mix precommit --max-cases 4` still stops at the unchanged `%{operator_path: 1}` hygiene finding. See `evidence/r2-precommit.log`.

Review follow-up found no remaining issue in these two corrections. No machine transition, request ID, exit code, retry behavior, or persistence contract changed in this round.

Lesson for coordinator tracking: I applied the write-delivery label to all successful HTTP answers, then changed existing read assertions to match it. That hid the distinction between a successful read and a saved write. No matching prior lesson or hook was found in the read-only search. The regression check is built in `test/foreman/cli_results_test.exs:123`: it blocks a pending read with `kind: saved` and passes an unchanged pending response. The matrix also requires successful writes to retain `kind: saved`. No lesson ticket was created because the brief reserves ticket creation for the coordinator.

The round-2 best-effort report sender returned `foreman and spool unavailable; event not saved; agent may continue`. The report and evidence files are saved, but the board update is unconfirmed.
