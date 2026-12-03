# fm-9i7 build report

Implemented in `fix/merge-retry`, uncommitted, against `85e69f2eeea4aca8c3ce57ac8b805f1c0ceaed4c`.

## Changed

- `lib/foreman/merge.ex:75` locks the existing action before deciding whether to retry. A failed action without a recorded merge resets through the declared `retry` transition and enqueues one new job. Merging, retargeting, and merged actions remain unchanged.
- `lib/foreman/merge/record.ex:13` adds an attempt number. Both workers carry it through claiming and completion. Reconciliation ignores terminal jobs from older attempts. This prevents an old job from claiming or failing the reused action.
- `lib/foreman/merge/merge_job.ex:48` polls unknown mergeability with six five-second waits before failing. Each read validates the approved head again. Tests inject sleep, so they do not wait thirty seconds.
- `lib/foreman/merge/action.ex:30` declares polling and retry behavior. Regenerated `docs/machines/action.md`. The request machine is unchanged.
- Added `priv/repo/migrations/20261203175409_add_merge_attempt_generation.exs`. Existing actions and jobs without an attempt number use attempt 1. The migration must precede application rollout.

## Acceptance evidence

All references below are in `test/foreman/merge_job_test.exs`.

| Requirement | Evidence |
| --- | --- |
| A second request after failure starts a new job for the same head | Line 62 exercises enqueue and both workers' production `perform/1` paths with a fake forge. The retried merge and child retarget finish successfully. |
| Merging or merged actions do not start a second job | Line 194 checks job counts for merging, retargeting, and merged actions. |
| Concurrent approvals start only one retry | Line 94 uses separate Postgres connections and checks that only one new job exists. |
| Unknown mergeability waits before failure | Lines 153 and 167 cover recovery and exhaustion after exactly six five-second waits. |
| The approved head remains required | Line 182 moves the head during polling. Lines 377 and 416 retain the existing moved-head regressions. |
| Old attempts cannot affect a retry | Line 209 covers old claims, terminal-job reconciliation, and late completion. |
| A failed retarget cannot repeat the merge | Line 229 retains the merge SHA and checks that no new job starts. |

The first retry regression failed with `left: "failed", right: "merging"` before the fix. The polling regression failed with `error: "not_mergeable"` before polling was added. See `evidence/red-retry.log` and `evidence/red-poll.log`.

## Final gate

All Mix commands ran in this worktree with `MIX_TEST_PARTITION=merge-retry`, `TMPDIR=/private/tmp/merge-retry/`, and the Pi shim directory removed from PATH. OTP is 29; this checkout has no `.tool-versions`. Created and migrated only the isolated test database.

- Focused command: `mix test test/foreman/merge_job_test.exs test/foreman/merge_action_test.exs test/foreman/merge_request_test.exs test/foreman/human_merge_sync_test.exs --max-cases 4`.
- Focused result: **50 tests, 0 failures**. See `evidence/risk-proof.log`.
- Final full suite: `mix test --max-cases 4` returned **5 properties, 1784 tests, 27 failures**, exit 2. The unchanged base had 1776 tests and the same 27 failures.
- `comm -3 evidence/base-failures.txt evidence/gate-suite-failures.txt` produces no output. `evidence/failure-delta.txt` is empty. Full logs retain every failure name and diagnostic.
- `mix precommit --max-cases 4` stops at `Repository hygiene failed: %{operator_path: 1}`, exit 1. Scanning the base revision with the same hygiene function reports the same finding. See `evidence/base-hygiene.log`, its saved script, and `evidence/final-precommit.log`.
- Ran the remaining checks separately: compile with warnings as errors, format check, and `git diff --check` passed. Python script tests passed: 24 tests.
- The extra combined flake check hit one PaneEnvironmentTest failure. Re-running that file alone passed: 1 test, 0 failures. CoordinatorIntegrationTest and CLITransportTest passed in the combined check. The final full suite had none of these failures.

The inherited failures concern Linux process and journal APIs on macOS, unavailable Claude, tmux window behavior, and filesystem notification behavior. No unrelated fixes were made.

## Standards review

Reviewed first against AGENTS.md and the house baseline. Polling initially used a local branch for its wait decision; moved that decision onto the declared Action machine before the final review. No open Critical or Important findings. Declined to judge unrelated baseline failures. Ready.

## Spec review

Reviewed second against fm-9i7 and the brief. Both acceptance lines have tests. A failed retarget remains non-retryable because the head has already merged, as required by the one-merge-per-head rule. No missing requirement or scope expansion found. Live GitHub execution was excluded by the brief. Ready.

## Risk review

Reviewed third. The safety fact has executable proof: only the current attempt can claim or finish the action, and every merge validates the approved head. The 50-test run covers concurrent approvals, stale jobs, polling, failed retargets, and human-merge policy.

The unique head index is unchanged. GitHub still receives the expected SHA at `lib/foreman/forge/github.ex:260`, with transport retries disabled at line 295. An already-issued remote write cannot be revoked; GitHub's existing atomic guard remains the final check for an ambiguous result. No stronger exactly-once transport guarantee is claimed.

No open Critical or Important findings. Deployment requires the new migration. Live deployment and GitHub behavior were not tested because the brief prohibits them. Ready. Detailed sequential reviews are in `evidence/review-*.md`.

## Open work

No ticket-specific work remains. The baseline failures and hygiene finding remain open. No commits, pushes, merges, ticket closures, browser checks, or board restarts were performed.
