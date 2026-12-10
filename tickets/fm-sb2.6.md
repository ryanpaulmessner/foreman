---
id: fm-sb2.6
title: "Import task"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: ["fm-sb2.3","fm-sb2.4","fm-sb2.5"]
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
Decision 18. One task with a dry run that prints every change and writes nothing, and a real run. Each step can run again with no second effect. It: writes the new foreman.toml from the old one (factory root, checkout paths, every other table, repositories with no forge) and keeps the old file beside it; checks that every repository key, ticket prefix and rule in the old file has the same value in the tree, and stops with a list and writes nothing if one does not; gives a worker name to existing session rows (main coordinator becomes foreman, an epic coordinator becomes coordinator, a Pi build becomes builder, anything else stays empty); gives pending cards of a gate kind their gate name; reports each ticket whose stored stage is not a state of the generated machines.

The real run on live data is not part of this ticket. Test on a copy of the live database and of the live foreman.toml that the coordinator gives you.

## Interfaces
Consumes: the config form of ticket 5, the worker column of ticket 6, the gate fact of ticket 7.

## Acceptance
- [ ] The dry run against the copies prints its changes and writes nothing (checked by a dump comparison before and after).
- [ ] The real run on the copies gives the same repositories with the same keys and rules, zero tickets with an unknown stage, and a second run that reports no change (spec acceptance check 11).
- [ ] A tree whose rule differs from the old file stops the run with the list and writes nothing.
- [ ] The old foreman.toml is kept beside the new one.
