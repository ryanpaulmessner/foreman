---
id: fm-sb2.5
title: "Cards carry their gate"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: ["fm-sb2.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-10
closed: null
close_reason: null
---

Spec: docs/specs/open-factory-spec.md in the foreman repo (decision numbers below are from it). Design pack: docs/specs/open-factory-spec.design.md. Branch: build on the long-lived open-factory-spec branch of this repo; the PR base is that branch, with the base exception (decision 1). Decision 18 holds for every ticket: touch no live board data, live foreman.toml, handoff or running session; use a preview board with its own database.

## What to build
Decision 14, last two rules. When a card of kind review_ui, push, open_pr or merge is asked, the board records the gate name from the blueprint in the card's facts. `foreman factory check` fails when one of those four kinds is named by no gate or by more than one. The kinds decision, chore and batch need no gate. With no factory root, cards behave as today.

## Interfaces
Consumes: the loaded config of ticket 5 (gates with their card kinds). Produces: the gate name in card facts, which the import task fills for pending cards.

## Acceptance
- [ ] On the preview board, a push card for a committed ticket carries gate push; a review_ui card carries gate try_it.
- [ ] A fixture tree with no gate for merge, and one with two gates for push, each fail the check with a finding that names the kind.
- [ ] No card text, option or page changes.
