---
id: fm-eww.8
title: "Restart banner shows model unknown for a board-started main coordinator"
type: bug
status: closed
priority: 2
parent: fm-eww
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-07
close_reason: "Merged in PR 75 (3e46f78). Try-it answered Works on 2026-12-07."
---

Found on 2026-12-07 in the real restart check (builds/fm-eww.5/report.md, finding 4). The row of a main coordinator started by the board has no model (planning_fields/2 takes the model from the parent), so the banner shows: claude · model unknown.

## Acceptance
- [ ] The banner shows the model of a board-started main coordinator, or leaves the model text out when it is not known.
