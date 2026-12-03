# fm-y8g.3 report

Implemented in `feat/cli-token`, without commits or CLI installation. Base is `b65ea67a147808dc760624cf01774467b050cf4f`.

## Changed

- `lib/foreman/cli_transport.ex` distinguishes `token_missing`, `token_rejected`, and `too_large`. Diagnostic data survives the spool attempt but never enters the queued request.
- Missing or unreadable credentials name only `FOREMAN_TOKEN_FILE`. Rejection response bodies are discarded, so an echoed credential cannot enter these diagnostics.
- `lib/foreman/delivery_machine.ex` declares the `rejected` event and `spooling_rejected` state. Both initial and confirmation responses use these transitions. Regenerated `docs/machines/delivery_machine.md`.
- `lib/foreman/cli.ex` retains the request ID on stdout for the new failure kinds. JSON retains `warning` equal to `message`. Exit codes, request IDs, retry budgets, spool SQL, receipts, and the board API are unchanged.

## Results and evidence

Paths in this section are relative to the worktree. In the table, Q means `command queued for replay`; N means `command was not queued`. Each message cell gives the exact prefix followed by its exact suffix.

| Case | Kind | Message | Hint | Queued | Test |
| --- | --- | --- | --- | --- | --- |
| No token path, overlay read | `token_missing` | `FOREMAN_TOKEN_FILE is unset or unreadable; ` + N | `zsh -i -c 'foreman ...'` | No | `test/foreman/cli_token_results_test.exs:30`; built escript at `test/foreman/cli_transport_test.exs:71` |
| No path, unreadable file, or empty file; spool works | `token_missing` | `FOREMAN_TOKEN_FILE is unset or unreadable; ` + Q | `zsh -i -c 'foreman ...'` | Yes | `test/foreman/cli_token_results_test.exs:55`; actual Postgres row at `test/foreman/cli_transport_test.exs:254` |
| Same token cases; spool fails | `token_missing` | `FOREMAN_TOKEN_FILE is unset or unreadable; ` + N | `zsh -i -c 'foreman ...'` | No | `test/foreman/cli_token_results_test.exs:55` |
| 401; spool works or fails | `token_rejected` | `board rejected the token; stop and report; ` + Q or N | `foreman help` | Yes or no, matching spool result | `test/foreman/cli_token_results_test.exs:98` |
| 403; spool works or fails | `token_rejected` | `board rejected the token; stop and report; ` + Q or N | `foreman help` | Yes or no, matching spool result | `test/foreman/cli_token_results_test.exs:98` |
| 413; spool works or fails | `too_large` | `command is too large; send less; ` + Q or N | `foreman help` | Yes or no, matching spool result | `test/foreman/cli_token_results_test.exs:98` |
| 401, 403, or 413 on a read or transient write | Status kind above | Status prefix above + N | `foreman help` | No | `test/foreman/cli_token_results_test.exs:141` |
| Missing token on a transient write | `token_missing` | Token prefix above + N | `zsh -i -c 'foreman ...'` | No | `test/foreman/cli_token_results_test.exs:246` |
| Board down, spool works | `queued` | `foreman unavailable; event spooled for replay` | `foreman wait <request_id>` | Yes | `test/foreman/cli_results_test.exs:23`; real spool at `test/foreman/cli_transport_test.exs:231` |
| Board down, spool fails | `not_saved` | `foreman and spool unavailable; event not saved; agent may continue` | `foreman help` | No | `test/foreman/cli_results_test.exs:110`; escript at `test/foreman/cli_transport_test.exs:300` |

Every acceptance line in fm-y8g.3 has evidence above. The empty-environment test invokes the built escript with `env -i HOME=... PATH=...`, adding only a scratch `FOREMAN_URL` to avoid port 4747. A loopback socket is listening, but the CLI never connects. The fake-board test also fails if HTTP is attempted without a token.

Additional checks:

- All three kinds have exact JSON, stdout, and stderr assertions at `test/foreman/cli_token_results_test.exs:162`.
- Output and logs exclude the token, file content, and path at `test/foreman/cli_token_results_test.exs:205`. This includes malicious rejection bodies and a missing file.
- `invalid_video` remains `refused` with the board reason at `test/foreman/cli_token_results_test.exs:255`.
- Existing command exit codes, including 401, 403, and 413, are checked at `test/foreman/cli_results_test.exs:318`.
- Machine transitions are checked at `test/foreman/delivery_machine_test.exs:4`; `test/foreman/fsm_docs_test.exs` verifies the generated document.

### Group A final answers

A 401 or 403 ends confirmation with `token_rejected`. A 413 ends with `too_large`. None is resent after that answer. All three still attempt one spool write with the original request and ID. A failed spool changes the message to N, not the result kind. The matrix at `test/foreman/cli_token_results_test.exs:98` checks each status on the first send and after an initial timeout, with both spool outcomes and exact send counts.

## Verification

All Mix commands ran in this worktree with `MIX_TEST_PARTITION=cli-token`, `TMPDIR=/private/tmp/cli-token/`, and Pi shims removed from PATH. OTP is 29; the repo has no `.tool-versions`. Created and migrated only the isolated test database.

Failing-first evidence is in `evidence/token-red.log`, `status-red.log`, and `large-red.log`. The assertions observed `queued` instead of `token_missing`, then `unknown` instead of the two HTTP failure kinds. `evidence/focused.log` records three failures that exposed the missing plain-output ID branch. Additional matrix cases verify the shared behavior after those fixes rather than claiming independent red runs.

A mutation that removed `rejected` from the confirmation terminal events caused six failures. Restored the implementation before the final gates. See `evidence/mutation.log`.

Final focused command:

```sh
mix test test/foreman/{cli_token_results,cli_results,cli_transport,cli_confirmation,cli_confirmation_endpoint,delivery_machine,fsm_docs,request_api}_test.exs --max-cases 4
```

Final output:

```text
Focused: 219 tests, 0 failures
Full suite: 5 properties, 1812 tests, 27 failures
Python script checks: 24 tests, OK
Formatting and git diff --check: passed
mix precommit --max-cases 4:
** (Mix) Repository hygiene failed: %{operator_path: 1}
```

The untouched base full run had 1763 tests and 28 failures. PaneEnvironmentTest was the extra failure; its isolated rerun passed. CoordinatorIntegrationTest and CLITransportTest also passed separately. After removing that confirmed flake from the base list, `comm -3 base-stable-failures final-failures` is empty. All 27 final failures were present before changes.

Precommit stops at hygiene after compilation with warnings as errors. The same hygiene function scanned every blob in the named base and found the same single violation. This is a base-content comparison, not a claimed precommit run in a second checkout. The hygiene failure summaries also compare equal with `comm`. Formatting, Python checks, and the full suite hidden behind that early stop ran separately.

Logs, failure lists, the base hygiene script, and both empty comparisons are in `evidence/` beside this report. The final full suite retains baseline diagnostic noise from platform-dependent tests and existing CLI API tests.

## Sequential reviews

Detailed notes are in `evidence/review-standards.md`, `review-spec.md`, and `review-risk.md`. Reviewed the uncommitted diff against the named base, one axis at a time, without subagents.

- Standards: no remaining findings. Stateful behavior uses the declared machine; the failure kind is formatter data.
- Spec: fixed the Important plain-output gap exposed by the tests. New failure kinds now keep the write ID on stdout. No remaining findings.
- Risk: proved final statuses stop confirmation and preserve the original spool envelope. The mutation fails, the restored focused gate passes, and existing receipt and outage suites pass. No remaining findings.

## Open and not verified

The 27 baseline failures and existing hygiene violation remain open. No new tickets were created or closed. No live-board check, browser check, deployment, global CLI install, shell configuration change, or real-token access was performed. The epic's live-load acceptance remains for the coordinator.

## Round 2

Changed the `token_missing` hint to `zsh -i -c 'foreman ...'`, as requested. The caller replaces `foreman ...` with the same command. The old `zsh -i` opened an interactive shell without running the command or returning. Updated the result table and exact-output assertions for transport, JSON, stderr, and the built escript.

The updated tests failed four times against the old hint (`evidence/r2-red.log`). After the fix, the focused suite passed 219 tests. The full suite reported 5 properties, 1812 tests, and the same 27 stable baseline failures. Both `comm` comparisons are empty (`evidence/r2-comparison.txt` and `r2-gate-comparison.txt`). Formatting and `git diff --check` passed. Precommit still stops at the unchanged `%{operator_path: 1}` hygiene finding. Logs are `r2-focused.log`, `r2-full.log`, and `r2-precommit.log`.

Review follow-up found no other change to delivery, spooling, or exit codes. No shell configuration was read or changed, and the suggested interactive-shell command was not executed against the live board.

Lesson for coordinator tracking: I treated 'names a command' as sufficient for an actionable hint and missed that a bare interactive shell blocks an agent. The read-only lesson, hook, and feedback search found no matching check. The exact-output regression checks now block this mistake. No lesson ticket was created because this build's brief reserves ticket creation for the coordinator.

```text
check: better CLI output with regression tests, test/foreman/cli_token_results_test.exs
blocks: token_missing hint "zsh -i"
passes: token_missing hint "zsh -i -c 'foreman ...'"
build state: built; failing-first evidence in evidence/r2-red.log
```
