---
id: fm-ua3.12
title: "Failed merge action blocks every retry at the same head sha"
type: bug
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-16
closed: null
close_reason: null
---

A merge that fails as not_mergeable (for example GitHub reporting mergeable=UNKNOWN just after another merge) leaves a failed merge_actions row. The unique index merge_actions_remote_number_head_sha_index (remote, number, head_sha) makes every later ask merge for the same PR and sha reuse that row, so the new card fails at once with the old action id. Seen 2026-11-16: PR #35, action 43, request 987693c2 failed without a new attempt while GitHub showed MERGEABLE/CLEAN.

Workaround used: merge main into the branch for a new head sha, push, ask merge again.

- [ ] A new merge request after a failed action makes a new attempt (new row, or the failed row reset by a declared transition)
- [ ] A merge that is in flight or done for the same sha is still not duplicated
- [ ] not_mergeable while GitHub says UNKNOWN is retried (or reported as unknown, not failed)
