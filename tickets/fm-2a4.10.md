---
id: fm-2a4.10
title: "Done strip card: hover title is a raw ISO time; long names have no hover title"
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

Found on 2026-12-07 in the build of fm-2a4.8. The Done card title attribute is DateTime.to_iso8601 of the finish time (sessions_live.ex, Done strip). The house rule is the shared human time format, with the full time on hover. At 1440 and 820 a long session name is cut with no hover title for the full name.

## Acceptance
- [ ] The hover text of the finish time uses the shared human format.
- [ ] A cut session name has its full name on hover.
