---
id: fm-9mm.24
title: "A build whose coordinator cannot resume has no Resume or Relaunch until Start fresh"
type: task
status: closed
priority: 2
parent: fm-9mm
blocked_by: ["fm-9mm.23"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-05
closed: 2026-11-13
close_reason: "PR #30 merged (2f448b5); deployed"
---

Found by the fm-9mm.15 review (2026-11-05). Spec R10: a dead build always has a way back. When the build cannot resume and its coordinator ended and cannot resume, the page shows Relaunch build off ("<coordinator> ended and cannot resume.") and nothing else until Ryan presses Start fresh on that coordinator. Decide and build the path: for example offer Start fresh for the coordinator from the build's page, or send the relaunch note to the main coordinator.

## Acceptance
- [ ] A dead, non-resumable build under a dead, non-resumable coordinator offers one working control on its own page (LiveView test).

## Notes
- 2026-11-06 claude: Ryan 2026-11-06 (card f0b76c6a): Start fresh the coordinator, then relaunch. The build page gets one control that starts a fresh coordinator from its handoff, then sends it the relaunch note. Build after fm-9mm.23 (same note path).
