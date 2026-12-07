---
id: fm-eww.10
title: "Sessions that ended in a restart before the pane id fix keep their old pane id"
type: task
status: open
priority: 2
parent: fm-eww
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: null
close_reason: null
---

Found on 2026-12-07 in the build of fm-eww.6. The fix clears pane_id when a session ends in a restart. Rows that ended before the fix keep the id, so a new pane with the same id can be taken for the old session. Decide: a one-time data migration that clears pane_id on ended rows, or no action (the rows age out). Needs a count from the live database first.

## Acceptance
- [ ] The count of ended rows with a pane id is known.
- [ ] The rows are cleared by a reversible-safe migration, or the ticket is closed with the reason for no action.
