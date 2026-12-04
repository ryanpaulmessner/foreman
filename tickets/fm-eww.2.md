---
id: fm-eww.2
title: "Save the last screen while a session runs and when its agent exits"
type: task
status: closed
priority: 2
parent: fm-eww
blocked_by: ["fm-eww.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 57; try-it and merge cards answered"
---

Spec: `docs/specs/session-recovery.md`. Design pack: `docs/specs/session-recovery.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

the monitor saves the last 200 lines of each live session at most one time per 60 s, only when its output changed; the board's two launch lines call `foreman session capture` when the agent exits; that call ends a default-server session with the reason "exited". The ended page shows "Screen from <time> ago" and its source. Covers decisions 7 and 8.

## Acceptance

- [ ] A working session's screen is saved at most one time per 60 s, and only when its output changed: 10 idle sessions for 10 minutes cause no save.
- [ ] A save from the monitor never replaces a save from exit, stop or park.
- [ ] An agent that exits in a board-launched session and in a board-launched coordinator leaves a screen saved "when the agent exited".
- [ ] For a session on the default tmux server, the exit call ends the row with the reason "exited"; the pane's "press enter" line still shows.
- [ ] The ended page shows "Screen from <time> ago" and the source.
