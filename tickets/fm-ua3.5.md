---
id: fm-ua3.5
title: "Shared test environment for builds"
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

Retro finding 7 (notes/2026-11-13-retro-coordinator-workflows.md). Every build copies deps, builds _build and creates test databases. Provide a shared, safe setup (prebuilt deps cache, per-build MIX_TEST_PARTITION, symlink-free TMPDIR, the PATH fix) behind one command or brief slot.

- [ ] A new worktree runs mix test with one setup command
- [ ] Two builds in parallel do not share a test database
