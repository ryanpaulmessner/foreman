---
id: fm-uo5.4
title: "Turn the gate on for work"
type: task
status: closed
priority: 2
parent: fm-uo5
blocked_by: ["fm-uo5.2"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-13
close_reason: "Check 10 passed (card 9f3fdf3a); work try_it paths enabled (chore e246bf24)"
---

## What to build
Spec decision 12 and check 10. Check with Ryan that one sign-in in his browser covers report_system previews on two different ports. If it does, post a chore card that adds work's try_it paths (ReportSystem/lib/*_web/**, ReportSystem/assets/**, confirmed against the tree). If it does not, bring it back to Ryan before any change.

## Acceptance
- [ ] Check 10 result recorded on this ticket.
- [ ] Work push for a UI change without a Works card is refused; with one, accepted.

## Notes
- 2026-11-13 user: Check 10 passed (Ryan, card 9f3fdf3a, 2026-11-13): after signing in to report_system preview :5110, preview :5114 opened signed in. One sign-in covers all preview ports.
