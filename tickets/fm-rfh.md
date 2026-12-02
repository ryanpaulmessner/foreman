---
id: fm-rfh
title: "Preview reconciler drops previews it did not start, matched by worktree, when an earlier ticket on that worktree has ended"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-10
closed: null
close_reason: null
---

**Found 2026-11-10 by the IHS filter-redesign coordinator (work repo).** `Foreman.Previews.reconcile_one/3` (lib/foreman/previews.ex:207-214) finds devserve metadata by `worktree` only. If the board's preview row for that worktree belongs to a ticket that has ended (`ended?`), it transitions the row to :stop and then `stop_preview` runs `devserve down <unit> --drop-db` (previews/devserve.ex:27) on whatever preview is on that worktree.

Case: row 91 (`work`, work-n7p.22, state stopped) holds the worktree ~/dev/work/fix-branches/fix-filter-bar-region-scope. Ticket work-n7p.22 was closed 2026-11-09. A stacked slice (work-n7p.23) uses the same worktree, and its preview, started by hand with owner filter-design, is stopped and its database dropped within ~6 s of every `devserve up` (5 tries). The day before, closing n7p.22 dropped the coordinator's running preview and its database the same way. `insert ... on_conflict: :nothing` (previews.ex ~200) keeps the old ticket's row when a later ticket on the same worktree is dispatched.

Fix idea: stop and drop only a unit the board started (devserve owner starts with `foreman:`, set in reconcile_one's adapter.up), or match on the unit the row recorded in its own metadata rather than any unit on the worktree. When a later ticket is dispatched on the same worktree, move the row to that ticket. Add a test: a stopped row for an ended ticket, plus a devserve row on the same worktree with a non-foreman owner, gives no down call.
