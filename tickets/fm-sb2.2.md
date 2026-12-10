---
id: fm-sb2.2
title: "Generate the stage and epic machines from a blueprint"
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
Decisions 10, 11, 14 and 15. Define the x-foreman machine format: on a scope the machine name, initial state, events with their source, groups, guards by name and all rows in today's order with today's groups; on a stage the states it holds. A generate command reads a tree and writes the declaration part of the stage machine and of the epic machine as committed Elixir source that carries the digest of the blueprint. Guards stay as named functions in foreman. Add steps 4 and 5 to `foreman factory check`: the house rules of decision 14, and "the committed generated source equals a fresh generation". Use a fixture tree in this repo that holds the full blueprint with rows; ticket 4 puts the same rows in the real tree.

This is the riskiest ticket. Write the matrix comparison test first.

Rules the generated stage machine must keep (decision 15): a ticket is not committed before a review unless the coordinator did the work itself; a builder cannot commit a ticket that is not in review; a claimed event that is out of order is refused with the current stage and the next command; an observed event is never refused; only a reopen moves a ticket out of done; only a revive moves it out of abandoned; a ticket reaches merged only when GitHub reports the merge; an agent moves a ticket between stages only along a spec edge. Where a rule and today's matrix differ, the matrix wins.

The design pack's State part has the Now diagrams, the checked chart and the TLA+ model location; copy the model into this ticket's evidence.

## Interfaces
Consumes: the tree reader of ticket 2. Produces: the x-foreman machine format (ticket 4 writes it in the real tree), the generate command, the blueprint digest that ticket 5 compares at config load.

## Acceptance
- [ ] The generated transition matrices for stage and epic are identical, cell for cell, to docs/machines/stage.md and docs/machines/epic.md at the commit where the long-lived branch starts (spec acceptance check 3). The generated machine docs do not change.
- [ ] The full suite has no new failure against the known list.
- [ ] Each of these, in a copy of the fixture, makes the check fail with a finding that names it: a claimed row between two stages with no spec edge; a state held by no stage; a state held by two stages; a spec edge with no move between its stages; a hand edit to the generated source.
- [ ] A row into or out of an ended state, an observed row between any two states, and a start edge with no row all pass.
- [ ] Generating two times gives the same bytes.
