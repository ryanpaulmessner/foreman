---
id: fm-txy
title: "A foreman build that runs the test suite is marked ended on the live board (a test path calls the real foreman session capture)"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-08
close_reason: "Merged in PR 81 (b556ca6). Cause: SessionTmuxTest ran a launch line with the build pane environment. Not live until the next board update."
---

Found on 2026-12-07, about one hour after the live board was updated to main 818ad5a. Two Pi builds in foreman worktrees (ask-proof, pane %1438; ui-polish, pane %1439) were marked ended with end_reason exited on the live board 70 to 100 s after launch, while both still ran. For each, session_captures has a row with reason exit whose output is the real screen of the build pane. So foreman session capture ran with the build own environment (TMUX, TMUX_PANE, FOREMAN_SESSION, the token file from the shell profile, default FOREMAN_URL) and reached the live board; SessionCaptures.record_exit then ends a default-server row. Neither Pi exited and pi-window does not call it. The only caller in the repo is the launch line in lib/foreman/session_launch.ex (; foreman session capture; after the agent command). Suspect: a test, or a preview step, runs that launch line (or the CLI) for real with the inherited environment while the build runs its base suite. A build of another repo (cms-builder) was not ended. Before the update the old board code did not end the row, so this was not seen.

Risk: the same leak can let a test or a preview write other things to the live board (session state, asks).

## Acceptance
- [ ] The exact path is named with evidence (which test or script, which environment variables).
- [ ] The test suite and previews cannot reach the live board: the environment is cleared or pointed at a dead URL in test_helper, and a test proves it.
- [ ] record_exit does not end a row when the request does not come from that row own pane and server (or the cause above makes this not needed; say why).
- [ ] A full mix test run inside a registered Pi build leaves its live row untouched (proved on a scratch board).
