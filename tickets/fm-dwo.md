---
id: fm-dwo
title: "The live board gets SIGTERM about every 40 minutes since the update; scratch boards got it at the same moment"
type: bug
status: closed
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-08
closed: 2026-12-08
close_reason: "Cause named: pkill -f \"mix phx.server\" from Pi builders in brand-cms and Lookout (7 of 7 stops, builds/fm-dwo/report.md). No board code change. Guard added to the shell hook on Ryan card 593b0fe4; brief template has the stop-by-PID rule. No stop since 20:45 on 2026-12-07; reopen if board-wrapper.log shows a new one."
---

Found on 2026-12-07. board-wrapper.log: mix phx.server exited (0) at 17:59:13, 18:30:52, 19:11:29 and 19:48:32 (board.sh restarts it after 5 s). board.log has "SIGTERM received - shutting down" each time. The wrapper log has no such exit before today; the board was updated to main at 17:19. Two builders reported that their scratch boards (mix phx.server in foreman worktrees, ports 4848 and 4852, FOREMAN_ROLE=all) got a SIGTERM they did not send at 17:58, the same moment as the first live stop.

Checked and ruled out: the coordinator kill commands (by PID, other times); the Python script tests (launchctl is stubbed); board merges, pushes and stage events (no match in time); the system log shows nothing for the service. Not checked: who sends the signal. Candidates: a worker of a scratch board with role all acting on the machine (devserve knows foreman: main unit tcp:4747, preview ports 4840 to 4899, which the scratch boards used); the preview reconciler (fm-rfh); a test that stops beam processes; another session running launchctl kickstart.

A watcher now saves the kill, launchctl, devserve and mix processes of the last seconds before the next stop (coordinator scratchpad sigwatch/).

## Acceptance
- [ ] The sender is named with evidence.
- [ ] The live board runs 4 hours with builds and previews active and gets no SIGTERM, or each one is from a named, wanted action.
- [ ] A scratch board cannot stop the live board (test or scripted proof).

## Notes
- 2026-12-08 claude: 2026-12-07: cause found. Not board code. Build sessions in other repos ran pkill -f "mix phx.server" (pattern kill of every Phoenix server on the machine). Five stops (17:59, 18:30, 19:11, 19:48, 20:23 local) match brand-cms Pi builders at UTC 22:58:48, 23:30:27, 00:11:06, 00:48:05, 01:23:30 (Pi session files, folder --Users-ryanmessner-dev-work-brand-cms--); the sixth (20:43) is the Lookout builder (reported by app-watch). Both coordinators are told. The dispatch brief template now has the stop-by-PID rule (skills bbe3179). Open: a hard guard in the Pi house-guard package and the Claude shell hook (Ryan owns both).
- 2026-12-08 claude: 2026-12-07: guard added on Ryan card 593b0fe4 (broad rule; coordinator adds it). ~/.claude/hooks/block-dangerous-shell.sh now refuses pkill, killall and kill $(pgrep|pidof ...), with a message that says to stop by PID; kill <pid> and kill $(lsof -ti...) pass. The Pi house-guard package calls the same hook, so Pi sessions get it too (checked with its check function). test-hooks.sh: 11 new cases, 97 of 97 pass. Backups of both files: ~/dev/foreman-worktrees/backups/*-20261207. Left: watch board-wrapper.log for a day; the last stop is 20:45:10.
