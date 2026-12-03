---
id: fm-ua3.15
title: "Forge sync links a PR to every ticket its body mentions, so a passing mention moves a ticket to merged"
type: bug
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-18
closed: null
close_reason: null
---

Found 2026-11-18 by work-a8 (work-44n).

ReportSystem PR #690 (feat/chat-open-race, a chat fix) mentions work-44n and work-p8x.66 in its Evidence section ("their causes are written up in work-p8x.66 ... and work-44n"). `Foreman.Forge.Stack.links/2` scans title, branch and body with the same weight, so the sync linked #690 to work-44n: cr_opened (event 3834, committed -> pr_open) and cr_merged (3837, pr_open -> merged) at 2026-11-18 20:30-20:36Z. work-44n's real PR is #683 (fix/flaky-suite-tests), still open. At merged the ticket allows only progress and abandon, so request_changes and the push card for the rebased #683 are refused.

The stage machine has no event that undoes an observed merge, so a wrong link cannot be corrected without workarounds.

Fix to decide: link from title and branch only, or count a body id only when the PR head SHA matches the ticket's recorded commit or a closing keyword names it; and give the coordinator a recorded way to unlink a wrong CR (an observed cr_unlinked or similar), not a database edit.

Acceptance:
- [ ] A PR whose body only mentions a ticket id does not move that ticket's stage.
- [ ] A wrongly linked CR can be unlinked through a recorded event, returning the ticket to its stage before the link.

## Notes
- 2026-11-18 claude: 2026-11-18: corrected work-44n (Ryan approved card 85bc3415) with abandon, revive, coordinator commit 1037e89 (events 3844-3846). #690 was not re-linked. The sync also did not re-link the already-open #683, because it emits only on snapshot changes; the unlink fix should re-link the ticket's open PRs.
- 2026-12-03 claude: 2026-12-03: seen again. The body of PR 39 (fm-w7e.1) named fm-w7e.2 in a sentence ('no caller until fm-w7e.2'). When PR 39 merged, the board moved fm-w7e.2 to 'merged' while its build was still running, and then refused that build's report event. A mention in prose must not link a PR to a ticket.
