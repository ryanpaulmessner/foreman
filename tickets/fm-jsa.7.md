---
id: fm-jsa.7
title: "foreman send for agents"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: ["fm-jsa.3","fm-y8g.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged in PR 67; live proof on a scratch board"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

`foreman send` for agents (decisions 7 and 8). Needs the exit-code scheme of the CLI spec: `fm-y8g.4` must be done first.

- `foreman send <session> "<text>" [--timeout <s>] [--wait]` puts a message in the queue for a live session found by its registered name and waits for its end state. Default hold 60 s.
- The board finds the sender by its registered session name, as it does for an ask. Allowed: a coordinator to its builds and to other coordinators; a build to its own coordinator. All other pairs are refused.
- The typed text starts with `[foreman from <sender>; reply with: foreman send <sender> "<text>"]`. With the tag the text is 1 to 2000 bytes.
- `--wait` also waits until the target next becomes idle or waiting, and prints that state.
- Results use the kinds of the CLI spec plus the message states: exit 0 for "sent, started"; one code each for "sent, not started", "not entered", "expired" (the output says nothing was typed) and "session ended".

## Interfaces

Consumes: `enqueue` and the message end states from ticket 3; the result kinds and exit codes from fm-y8g.4. Produces: the `foreman send` command, used by the skills ticket.

## Acceptance

- [ ] A coordinator sends to its idle build: exit 0, "sent, started", and the text with its tag is in the build's pane.
- [ ] The build stays busy past the timeout: "expired, nothing was typed", its own exit code, and nothing is typed later.
- [ ] A session that is not the target's coordinator, its build or a coordinator is refused.
- [ ] `--wait` returns the target's next idle or waiting state.
- [ ] `foreman help send` lists the flags if the help table exists at that time.
