---
id: fm-sb2.3
title: "The board reads repositories and rules from the tree"
type: task
status: open
priority: 2
parent: fm-sb2
blocked_by: ["fm-sb2.1"]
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
Decisions 3, 4 and 12. foreman.toml can name a factory root. When it does, repositories and their rules come from the tree; foreman.toml gives each declared repository its checkout path, code path, color and enabled flag, and keeps full entries for repositories with no forge and every other table it has today. A repository in both places is a config error that names the key. A foreman.toml with no factory root is read exactly as today. The config watcher also watches the tree and reloads on a change. When the tree is not valid or cannot be read, the board keeps its last good config and Settings shows the first error and its file in the existing config error place. When the tree's blueprint digest differs from the compiled digest, the board keeps running and that place shows: "The factory blueprint changed. Generate the machines and update the board." No page file changes; if one must, stop and ask.

The design pack's "Config load and reload" flow is the shape.

## Interfaces
Consumes: the tree reader (ticket 2) and the blueprint digest (ticket 3; until it lands, compare against a stub the ticket names). Produces: the loaded config with repositories, rules, workers and gates, which tickets 6, 7 and 9 read.

## Acceptance
- [ ] With a factory root: the same repositories, keys and rules as the old file gave, shown by a test that loads both forms and compares the result.
- [ ] With no factory root: the config result is identical to main for the same file.
- [ ] Changing a repository's merge base in factory.yaml changes the base the next open-PR card expects, after a reload and with no restart (spec acceptance check 6).
- [ ] A repository with no forge, listed only in foreman.toml, loads and works as today.
- [ ] A repository in both places, an unreadable tree and an invalid tree each give the stated error text and keep the last good config.
- [ ] A changed blueprint with no generate step gives the Settings text above and the board still serves pages (spec acceptance check 9).
