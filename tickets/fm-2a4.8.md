---
id: fm-2a4.8
title: "Done strip card cuts the finish time at phone width"
type: bug
status: closed
priority: 2
parent: fm-2a4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-04
closed: 2026-12-07
close_reason: "Merged in PR 74 (2757b36). Try-it answered Works on 2026-12-07."
---

Found on 2026-12-04 in the review of fm-jsa.6 (`builds/fm-jsa.6/evidence/r2-done-390x844-review.png`). At 390x844 the card in the Done strip on Sessions shows "finished 2…" where it must show "finished 2 min ago".

## Acceptance
- [ ] At 390x844 the card shows the full finish time (wrap or a second line), light and dark.
- [ ] `verify ui` of Sessions with one Done session at 1440, 820 and 390.
