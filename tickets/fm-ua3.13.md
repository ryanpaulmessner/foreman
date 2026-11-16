---
id: fm-ua3.13
title: "board-update refuses any local tracked edit in the main checkout"
type: bug
status: closed
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-16
closed: 2026-11-16
close_reason: "PR #37 merged (baad5ea)"
---

deploy/board-update refuses when git status shows any modified tracked file. The main checkout nearly always carries another session's uncommitted edit (2026-11-16: tickets/fm-sr8.2.md), so the first real run (`--cli`) could not proceed.

git merge already refuses when an incoming change touches a locally modified file, and the script stops on a failed merge. So the checkout step only needs to refuse unmerged (conflicted) entries and an unfinished merge.

- [ ] A local edit to a file the merge does not touch: deploy proceeds and the edit is kept
- [ ] A local edit to a file the merge changes: git refuses, the script stops with FAILED merge, nothing reset
- [ ] Conflicted (unmerged) entries are still refused before fetch
