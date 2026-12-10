---
id: fm-sb2.8
title: "Verify the whole and go live"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: ["fm-sb2.6","fm-sb2.7"]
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
Coordinator task (verification plan, last line; decision 18, order at the end). On the heads of both long-lived branches: every spec acceptance check again on a preview board with its own database, a copy of the tree and a scratch tmux server; the health check against the known failure list; proof for spec acceptance check 12 (no row written by the new code in the live database, no edit to the live foreman.toml, handoffs or other epics' ticket files). Then, each on its own card for Ryan: the final merge of the foreman branch; the final merge of the skills branch; the board update on the old foreman.toml; the import dry run output and the real run; turning on the skills repo commit hook.

## Acceptance
- [ ] A report lists each of the 12 spec acceptance checks with its evidence.
- [ ] Ryan answered each go-live card; nothing was merged, updated or imported without one.
- [ ] After the import: the live board shows the same repositories as before, zero tickets with an unknown stage, and `foreman factory check` passes from the installed CLI.

Also blocked by sk-o47 and sk-v9n in the skills repo.
