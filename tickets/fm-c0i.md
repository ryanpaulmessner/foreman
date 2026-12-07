---
id: fm-c0i
title: "Time hover on the shared timestamp is a raw ISO string"
type: bug
status: in_progress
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

Found on 2026-12-07 in the build of fm-2a4.10. The shared relative-time component (TicketDetail.timestamp, about 43 uses, including the Waiting card time on Sessions) shows "2 min ago" with an ISO string as hover title. The house rule is the full human time on hover. SnoozeUI.full_time/1 has the format.

## Acceptance
- [ ] The hover title of the shared timestamp is the full human time in the board timezone.
- [ ] The datetime attribute stays ISO.
