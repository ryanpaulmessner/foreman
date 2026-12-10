---
id: fm-sb2
title: "Open Factory Spec compliance: foreman reads a factory tree"
type: epic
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

Approved spec: docs/specs/open-factory-spec.md (card 5acd6982). Design pack: docs/specs/open-factory-spec.design.md. Spec 1 of 4; automations, scorers and benchmarks follow. All work is on the long-lived open-factory-spec branch of the foreman repo and of the skills repo. Three tickets are in the skills repo and are attached to this epic on the board.

## Goal
A valid Open Factory Spec v0.1 tree at the root of the skills repo declares our repositories, workers, models, runner and flow, and foreman reads that tree: its repo rules, its launch settings and its two process state machines come from the tree and from nowhere else.

## Non-goals
- Automations, scorers and benchmarks. Each gets its own spec. The validator checks such files if they exist, but nothing runs them.
- Webhooks, cloud providers, integrations and `networkPolicy`. They are not declared. We cannot enforce a network policy, and an empty one means deny all.
- `mcpServers`. They stay in Ryan's own Claude and Pi settings. Declaring them would make a second copy.
- Runners that provision anything. The one runner file describes the Mac.
- Editing the existing handoff files in the work repo.
- Moving rules out of `CLAUDE.md` files or shell hooks.
- Any change to what the state machines allow. The generated machines must equal today's machines.
- Replacing tmux.
- Any new page, or a change to the layout of a page.
- Anti-goal: a ticket can make a move today's stage machine refuses. Anti-goal: the live board changes before Ryan has verified the whole branch.

## Acceptance checks
1. `foreman factory check` passes on the tree in the skills repo.
2. From outside our code: an independent JSON Schema 2020-12 validator, given Warp's schema files and our `factory.yaml`, each `worker.md` frontmatter and the runner file, reports no error.
3. Baseline: the generated transition matrices for `stage` and `epic` are identical, cell for cell, to the matrices in the machine docs at the commit where the long-lived branch starts. The full foreman test suite has no new failure against the known list.
4. Each of these, made in a copy of the tree, makes the check fail with a message that names the fault: a duplicate key; a second worker with role `foreman`; a stage named `end`; a scope where `end` cannot be reached; a worker that names a runner with no file; a claimed row between two stages with no edge; a state held by no stage; a hand edit to the generated machine source.
5. Changing the default model in `factory.yaml` changes the model of the next build launch with no other edit. The session row shows worker `builder` and the new model.
6. Changing a repository's merge base in `factory.yaml` changes the base the next open-PR card expects for that repository, after a config reload and with no board restart.
7. On a preview board from the branch, with a tree and a `foreman.toml` in the new form: the six repositories show as they do on the live board; brand-cms, which is only in `foreman.toml`, shows and works; a ticket goes from queued to committed through dispatch, report, review and commit; a build session's commit event is refused with the same text as today.
8. A build launched for worker `builder` receives the builder prompt and then the brief. A coordinator launched from the board receives the coordinator prompt.
9. A blueprint change in the tree without a generate step shows the Settings message of decision 12 and fails the check. The board still serves pages.
10. `foreman show <ticket> --overlay --json` and the sessions API give the worker name of a session launched from the branch, and an empty value for a row from before the change. No page differs from `main` except the Settings error text of decision 12.
11. The import task's dry run against a copy of the live database and the live `foreman.toml` prints its changes and writes nothing. Its real run on that copy gives: the same six repositories with the same keys and rules, zero tickets with an unknown stage, and a second run that reports no change.
12. From the start of the branch to the final merge card, the live board database has no row written by the new code (this epic's own tickets, sessions and cards are normal board use), and the live `foreman.toml`, the handoff files and the ticket files of other epics have no edit from it.

## Ask-first boundaries
- Any merge of either long-lived branch into `main`, and any update of the live board or the installed CLI.
- Any read-write use of the live board database or any edit to the live `~/.config/foreman/foreman.toml` before the final merge. The real run of the import task is one card that shows the dry run's output.
- Any edit to a handoff file, a `CLAUDE.md`, a shell hook, or Ryan's Claude or Pi settings.
- Adding a dependency to foreman (for YAML duplicate-key detection or JSON Schema), or installing any tool on the Mac.
- Any generated machine that differs from today's matrix.
- Declaring a repository that is not in `foreman.toml` today, or giving brand-cms a remote.
- Sending anything to Warp or to the spec repo.
- Any change to a page file.
