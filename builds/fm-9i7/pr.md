## Summary

Bug fix. A merge card for a pull request whose commit already had a failed merge attempt never tried again.

```text
enqueue(merge for remote, number, head)
  no action yet                      -> new action, one job
  action failed, nothing merged      -> retry: attempt + 1, one new job      (new)
  action merging, retargeting, merged -> no second job

merge job
  GitHub says mergeable "unknown"    -> wait 5 s, up to 6 times, re-check the head each time   (new)
  still unknown                      -> failed: not_mergeable
```

Each job carries its attempt number; a job from an older attempt cannot claim or finish the action. The expected head SHA check is unchanged.

## Evidence

- **Before:** on 2026-12-03 the first merge of one pull request ran while GitHub said "unknown" and failed; the second merge card failed at once with the same stored action.
  **After:** `test/foreman/merge_job_test.exs:62` (retry runs a new job and finishes), `:94` (two approvals at the same time start one retry), `:153` and `:167` (unknown is polled).
- 85 touched tests pass. Full suite: 1784 tests, the same 27 failures as the base (`builds/fm-9i7/report.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Adds `merge_actions.attempt` (integer, default 1). Run the migration before the new code serves. A wrong retry rule could merge one head two times; GitHub's own head guard is the last check and is unchanged.
