---
id: fm-dwo
title: "The live board gets SIGTERM about every 40 minutes since the update; scratch boards got it at the same moment"
type: bug
status: in_progress
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-08
closed: null
close_reason: null
---

Found on 2026-12-07. board-wrapper.log: mix phx.server exited (0) at 17:59:13, 18:30:52, 19:11:29 and 19:48:32 (board.sh restarts it after 5 s). board.log has "SIGTERM received - shutting down" each time. The wrapper log has no such exit before today; the board was updated to main at 17:19. Two builders reported that their scratch boards (mix phx.server in foreman worktrees, ports 4848 and 4852, FOREMAN_ROLE=all) got a SIGTERM they did not send at 17:58, the same moment as the first live stop.

Checked and ruled out: the coordinator kill commands (by PID, other times); the Python script tests (launchctl is stubbed); board merges, pushes and stage events (no match in time); the system log shows nothing for the service. Not checked: who sends the signal. Candidates: a worker of a scratch board with role all acting on the machine (devserve knows foreman: main unit tcp:4747, preview ports 4840 to 4899, which the scratch boards used); the preview reconciler (fm-rfh); a test that stops beam processes; another session running launchctl kickstart.

A watcher now saves the kill, launchctl, devserve and mix processes of the last seconds before the next stop (coordinator scratchpad sigwatch/).

## Acceptance
- [ ] The sender is named with evidence.
- [ ] The live board runs 4 hours with builds and previews active and gets no SIGTERM, or each one is from a named, wanted action.
- [ ] A scratch board cannot stop the live board (test or scripted proof).
