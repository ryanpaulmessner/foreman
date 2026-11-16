---
id: fm-ua3.2
title: "Board deploy script"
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
close_reason: "PR #36 merged (c7b29d0): deploy/board-update"
---

Retro finding 2 (notes/2026-11-13-retro-coordinator-workflows.md). One command does the deploy that is done by hand today: fetch and merge origin/main in the main checkout (stop on conflict), restart the launchd service, check /sessions returns 200, and check GitHub activity for a force push on main since the last deploy.

- [ ] Script refuses on a dirty or conflicted main checkout
- [ ] Prints each step's result; non-zero exit on any failure
- [ ] Coordinator handoff and foreman skill point to it
