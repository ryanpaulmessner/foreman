---
id: fm-ua3.9
title: "Ticket-number check in ask open_pr for work"
type: task
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-16
closed: null
close_reason: null
---

Harness audit (~/dev/work/notes/doc-cleanup-2026-11-16/done-E.md (Handoffs) and skills.md, handoff 5). For heads matching (fix|feat)/t-<n>-, refuse open_pr unless the title ends with (T-<n>) and the body has Fixes T-<n> or Refs T-<n>.

- [ ] Refused: --head fix/t-123-x --title "Fix totals"
- [ ] Refused: body without Fixes/Refs
- [ ] Passes: title "Fix totals (T-123)" with Fixes T-123
- [ ] Then delete the two memory notes named in the handoff
