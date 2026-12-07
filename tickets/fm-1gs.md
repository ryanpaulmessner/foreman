---
id: fm-1gs
title: "Flaky test: a quiet pane goes working to idle (real tmux race under load)"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-07
close_reason: "Merged in PR 76 (973ba35)."
---

`test/foreman/session_output_observer_test.exs:93` failed one time in a full-suite run on main (2026-12-03, machine load high: four builds and the suite) and passes alone three times in a row. The test starts a real tmux pane that prints 'started' and makes its first tick at once. If the tick runs before the shell has printed, the pane's activity mark changes after the first tick, the 120 s quiet time then starts at the second tick, and the row is still working at 121 s. Fix: wait until the pane shows 'started' before the first tick (poll capture-pane with a short limit). Not a product bug.
