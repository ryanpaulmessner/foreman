---
id: fm-ua3.6
title: "foreman wait --any"
type: task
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
close_reason: "PR #35 merged (e83a1cf): foreman wait --any; rate-limited poll warnings"
---

Retro finding 8 (notes/2026-11-13-retro-coordinator-workflows.md). The coordinator runs one background wait per card. `foreman wait --any <id> <id> ...` returns the first request to reach a final or answered state, with its id, in the same JSON shape.

- [ ] Returns when any listed request resolves
- [ ] Timeout and transport warnings behave like wait today
- [ ] foreman skill row added
