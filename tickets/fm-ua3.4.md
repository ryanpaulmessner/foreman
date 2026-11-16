---
id: fm-ua3.4
title: "One shared close-out command"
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

Retro finding 6 (notes/2026-11-13-retro-coordinator-workflows.md) and the harness audit (~/dev/work/notes/doc-cleanup-2026-11-16/done-E.md (Handoffs) and skills.md). Close-out stages (review, commit, try-it, push) are sent by hand and fall out of step. One command used by both dispatch and slice-loop runs the stage events in order from the facts (report path, commit sha, try-it card) and refuses out-of-order steps.

- [ ] Spec the command's inputs and refusals first
- [ ] dispatch and slice-loop both call it
