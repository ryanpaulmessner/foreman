---
id: fm-6z5
title: "Push card is refused with try_it_diff_failed when the local repo has not fetched the base"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-04
closed: 2026-12-07
close_reason: "Merged in PR 71 (f7c2a80): the gate fetches a missing base commit, or says run git fetch"
---

Found on 2026-12-04 while posting the push card for fm-jsa.6. `foreman ask push` printed `foreman refused command: try_it_diff_failed`. Cause: the try-it gate (`lib/foreman/requests/try_it_gate.ex`, `changed/3`) runs `git diff <base sha> <push sha>` in the worktree. The base sha comes from the board snapshot of the remote (main after a board merge), and the local repo did not have that commit yet. After `git fetch origin` the same command was accepted.

## Acceptance
- [ ] The gate fetches the base commit when the local repo does not have it, or the refusal says: run git fetch, then ask again.
- [ ] A test with a base sha that is not in the local object store.
