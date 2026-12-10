---
id: fm-ndr
title: "A builder can commit a ticket after a review has started"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-10
closed: null
close_reason: null
---

Found 2026-12-10 by the model check for the Open Factory Spec design pack (docs/specs/open-factory-spec.design.md, State).

The stage machine has no guard on commit from in_review, and nothing outside the machine checks the actor. Shortest path: queued, the coordinator dispatches, the build reports done, a review starts (the machine also takes the review event from any actor), then a commit event from the build session is accepted. A commit before the review is refused for a builder, as intended.

The house rule is that only a coordinator commits. The Open Factory work keeps this cell as it is, because it must not change what the machines allow.

Decision for Ryan: guard review and commit-after-review with the coordinator check, or leave it. If guarded, the change is one guard on two rows plus the refusal text, and it goes on main or on the open-factory-spec branch as a blueprint row change, whichever is live at the time.
