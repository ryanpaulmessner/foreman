---
id: fm-2fw
title: "Card snooze test expects the old exit code of foreman wait"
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
closed: 2026-12-04
close_reason: "Merged as PR 55"
---

On main after the merges of 2026-12-03, `test/foreman/snoozes_test.exs:58` fails: it asserts that `foreman wait --timeout 0` exits 0 while the card is pending, and the exit codes work made that 9. Each change passed alone; git merged them with no conflict. Fix: the test expects 9 for pending at the timeout and 0 for a final state. Found by the coordinator when the full suite ran on a branch merged with main.
