---
id: fm-ua3.11
title: "Timeout on foreman session register"
type: task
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

Harness audit (~/dev/work/notes/doc-cleanup-2026-11-16/done-E.md (Handoffs) and skills.md). relay open hangs when the board hangs because `foreman session register` has no timeout. Add a bounded timeout and a warning, like the other best-effort calls.

- [ ] Register returns within the timeout when the board does not answer
- [ ] relay open continues with a warning
