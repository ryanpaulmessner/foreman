---
id: fm-2a4.12
title: "State badge second line (finished 2 min ago) has a raw ISO hover"
type: bug
status: open
priority: 2
parent: fm-2a4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: null
close_reason: null
---

Found on 2026-12-07 in the build of fm-c0i. lib/foreman_web/session_state.ex, the badge second line: title is DateTime.to_iso8601. Use ForemanWeb.RelativeTime.full/1; session_state_test.exs asserts the ISO text and changes with it.

## Acceptance
- [ ] The hover is the full human time.
