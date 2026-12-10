---
id: fm-sb2.7
title: "Formal check of the generated machines"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: ["fm-sb2.2"]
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
The design pack says: Formal check: recommended. Property: the machine generated from the blueprint has the same transition matrix as the machine it replaced. Ryan starts the `create-formal-verification-skill` skill on the built code for that property; it leaves a repo-local verify skill. This ticket holds the property, the TLA+ model from the generation ticket's evidence, and the result.

## Acceptance
- [ ] A repo-local verify skill exists for the property and passes on the head of the long-lived branch.
- [ ] The dispatch close-out rule applies afterwards: a diff that touches the generated machines runs it.
