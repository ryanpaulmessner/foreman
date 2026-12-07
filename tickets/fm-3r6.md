---
id: fm-3r6
title: "mix precommit stops at foreman.hygiene on main: tickets/fm-4sj.md holds an operator path"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: null
close_reason: null
---

Found on 2026-12-07 in several builds. On main, mix precommit stops at the foreman.hygiene step because tickets/fm-4sj.md holds an operator path. Every build must then compare the full suite by hand instead of using the gate.

## Acceptance
- [ ] mix precommit passes the hygiene step on main (the ticket text is reworded, or the check has a reasoned exception).
- [ ] No other tracked file fails the check.
