---
id: fm-sb2.1
title: "foreman factory check: schemas and the spec's own rules"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: []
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
The command `foreman factory check [root] [--json]` (decision 13, steps 1 to 3). It validates each file of a tree against Warp's JSON Schemas, copied into the repo at a pinned commit of the spec repo with the commit recorded; applies the file rules (UTF-8, one mapping, duplicate keys refused, frontmatter fences, empty frontmatter is an empty mapping, line endings normalized); and applies the spec's cross-file rules for the factory, workers, blueprint and runners, and for automations, webhooks, scorers and benchmarks when such files exist. It exits non-zero on any finding. Each finding names the file, the rule and the fix. Fixture trees: one valid, and one for each spec-rule fault of spec acceptance check 4.

Adding a dependency (for duplicate-key detection or JSON Schema 2020-12) is ask-first: post a decision card with the choices before you add one.

## Interfaces
Produces: the check command and a tree reader (parsed factory, workers, runners, blueprint) that tickets 3, 5 and 6 use. Later tickets add steps 4 and 5 of decision 13 to the same command.

## Acceptance
- [ ] The valid fixture passes with exit 0; `--json` gives a list of findings that is empty.
- [ ] Each of these fixtures fails with a finding that names the fault: a duplicate key; a second worker with role foreman; no worker with role foreman; a stage named end; a scope where end cannot be reached; a start edge to end; a worker that names a runner with no file; a spawnableBy with a blueprint; an unknown top-level key without the x- prefix.
- [ ] A key that starts with x- is accepted where the schemas allow it.
- [ ] A tree with a symlinked file is not followed.
- [ ] The command works with no board running and writes nothing.
