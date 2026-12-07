---
id: fm-eww.7
title: "A resumed Pi build opens in its own window when the board started its coordinator"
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

Found on 2026-12-07 in the real restart check (builds/fm-eww.5/report.md, finding 2). SessionLaunch.parent_pane/2 needs the pane id of the parent row. A coordinator started by the board (Start main coordinator, or the batch resume) has a row with no pane id (AgentSessions.sync_planning/2 gets no :pane). So a resumed Pi build never opens in the window of such a coordinator (spec decision 20). Also check the case where the board socket and the default socket are different servers.

## Acceptance
- [ ] A Pi build resumed while its board-started coordinator is live opens in that coordinator window.
- [ ] Test with a coordinator row made by the board launch path, not a seeded pane id.
