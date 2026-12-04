---
id: fm-y8g.5
title: "foreman help from one command table"
type: task
status: closed
priority: 2
parent: fm-y8g
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 48; try-it and merge cards answered"
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

`foreman help` from one command table (spec decision 8).

- One table of commands and flags that covers every command of every parser: board commands, ticket-file commands, `doc`, `adopt`, `answer`, `coordinator`.
- `foreman help`, `foreman help <command>` and `foreman <command> --help` print usage from the table.
- `docs/sessions/bb-cli.md` gets a generated command reference section, and a test fails when it is stale.
- A test fails when a parser accepts a flag the table does not list, or the table lists a flag no parser accepts. The parsers stay as lenient as today.
- `foreman help --check <file>...` reads Markdown files, finds each `foreman ...` example in backticks or code blocks, and fails with the file and line of each unknown command or flag.

This ticket edits the same CLI files as the exit-code ticket; do not run the two builds at the same time.

## Interfaces

Produces: `foreman help --check <file>...` (exit 0 when all examples are known, non-zero with `file:line` lines when not), used by the skills ticket.

## Acceptance

- [ ] `foreman help ask` lists every flag the parser accepts for `ask`.
- [ ] Adding a flag to a parser without the table fails a test; so does a stale reference section.
- [ ] `foreman help --check` on a file with `foreman ask review_ui --no-such-flag` fails and names the file and line.
- [ ] `foreman help --check` passes on the foreman repo's own docs, and that run is in the test suite.
- [ ] No flag that a parser accepts today is refused after this ticket (test with the examples in `docs/sessions/bb-cli.md`).
