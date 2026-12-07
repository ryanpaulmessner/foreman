---
id: fm-ekd
title: "Try-it gate: accept a merge of the base when the branch's own page files did not change since the tried commit"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-07
close_reason: "Merged in PR 71 (f7c2a80): the gate compares the branch own page change"
---

## What happens

The push gate accepts a push only when an answered try-it card exists for a commit whose page files equal the pushed commit's (`Foreman.Requests.TryItGate`: `changed(facts, review_sha, paths) == []`). When a branch merges its base in (to resolve a conflict, or to get a new head after a failed merge), the diff from the tried commit to the new commit holds every page file that changed on the base. The gate then asks for a new try-it, although no page file of the branch's own work changed.

## Seen

2026-12-03, two times: the pins branch (fm-2a4.1) after a merge of main to get a new head; the message queue branch (fm-jsa.3) after GitHub reported a conflict from a criss-cross history. Each cost Ryan one more try-it card for pages he had already passed.

## Fix

Compare only the branch's own change: the page files that differ between the pushed commit and its merge-base with the base branch must be the same set with the same content as at the tried commit (for example `git diff <tried> <pushed> -- <the files the branch changes against the base>` is empty, and the files the branch changes against the base did not grow). A base change that touches the same page file as the branch still needs a new try-it.

## Acceptance

- [ ] A push of "tried commit + merge of the base", where the base changed other page files, passes the gate with the old try-it card.
- [ ] The same push where the base changed a page file that the branch also changes is refused (`try_it_missing`).
- [ ] A push with a new page change of the branch's own after the tried commit is refused, as today.
