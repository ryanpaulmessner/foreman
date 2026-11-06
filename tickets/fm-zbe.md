---
id: fm-zbe
title: "Forge sync links a PR to every ticket id named in its commit messages"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-06
closed: null
close_reason: null
---

Found 2026-11-06. PR #24 (restore of the PR #22 merge) carried commit 373022a 'tickets: file fm-9mm.23, fm-9mm.24 ...'. Forge sync recorded cr_opened and cr_merged for both tickets, so the board showed them merged while they were open and unbuilt; dispatch was refused until abandon + revive.

## Acceptance
- [ ] A ticket id that appears only in a commit that files or edits ticket files (tickets/*.md) does not link the PR to that ticket (test).
- [ ] A PR whose head branch or title names the ticket still links.
