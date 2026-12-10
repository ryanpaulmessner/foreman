---
id: fm-sb2.4
title: "Sessions are launched for a worker"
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
Decisions 5, 7 and 8. A migration adds one worker name column to sessions, which can be empty; the migration writes no row. A command `foreman factory resolve worker <name> --json` gives harness, model, runner and prompt text by the spec's inherit rules (factory default, then worker; omitted or null inherits; model and harness are exclusive). The board's session launcher starts a coordinator for worker coordinator and gives it the coordinator prompt before the task text. The dispatch event takes and records a worker name. A caller can still name a model for one launch; the session records both. The usage-limit fallback pairs are read from the tree when a factory root is set, else from foreman.toml as today. The worker name is in the session JSON of the CLI and the API. No page changes.

## Interfaces
Consumes: the loaded config of ticket 5. Produces: the resolve command and the dispatch worker field that the skills repo launch scripts use; the worker column that the import task fills for old rows.

## Acceptance
- [ ] Changing the default model in factory.yaml changes the model the resolve command gives for builder, with no other edit (spec acceptance check 5).
- [ ] A worker that sets its own harness or model overrides the default; null on model inherits; a worker with both model and harness is refused by the check.
- [ ] A coordinator launched from the preview board receives the coordinator prompt (seen in the launch command line the existing launch tests assert).
- [ ] `foreman show <ticket> --overlay --json` and the sessions API give the worker name for a session launched from the branch and an empty value for an older row (spec acceptance check 10).
- [ ] A board on main can read rows written by a board on the branch, and the reverse (the column is additive).
