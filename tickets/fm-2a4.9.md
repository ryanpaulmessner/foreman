---
id: fm-2a4.9
title: "Waiting strip cards cut their text at phone width"
type: bug
status: closed
priority: 2
parent: fm-2a4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-07
close_reason: "Merged in PR 77 (f35943f). Try-it answered Works on 2026-12-07."
---

Found on 2026-12-07 in the build of fm-2a4.8. At 390x844 the cards in the Waiting on you strip on Sessions use the same layout with truncate as the Done strip did, so "Waiting on you" and "name · time" are cut. The fix is the same phone rule as fm-2a4.8, for #waiting-sessions.

## Acceptance
- [ ] At 390x844 a Waiting card shows its full name and text, light and dark.
- [ ] Desktop and tablet do not change.
