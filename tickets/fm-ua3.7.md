---
id: fm-ua3.7
title: "Board read commands instead of raw psql"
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

Retro finding 9 (notes/2026-11-13-retro-coordinator-workflows.md). Coordinators read approval_requests, forge_snapshots and stages with hand-written psql and guessed columns. Add named read commands (for example `foreman requests --session <s>`, `foreman pr-state <repo> <pr>` with mergeable and head sha) with --json.

- [ ] Each psql read in the coordinator handoff has a command
- [ ] Handoff and skill use the commands
