---
id: fm-jsa.6
title: "A note to all coordinators waits 10 minutes and lists results"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: ["fm-jsa.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-07
close_reason: "Merged in PR 68 (196532c): note to all coordinators waits up to 10 minutes and lists results; try-it answered Works"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

A note to all coordinators waits 10 minutes and lists results (Ryan chose "Wait 10 min" on card b49fe4e7).

- The note becomes one queue message per coordinator and registered session, with a 10 min hold.
- The Sessions page shows a result list after Send, one row per target: "Sent", "Waiting to send (working)", "Not sent: still busy after 10 min", "Not sent: ended". Each row has the board's state dot beside the text.
- `foreman note --all-coordinators` prints the same list as JSON: for each target its name and state at the time the command returns (sent or waiting), so the caller knows the note can still arrive.

## Interfaces

Consumes: `enqueue` and the message end states from ticket 3.

## Acceptance

- [ ] A busy coordinator gets the note when it becomes idle inside 10 min; after 10 min its row says "Not sent: still busy after 10 min" and nothing is typed later.
- [ ] An ended coordinator is listed "Not sent: ended".
- [ ] The CLI output lists every target with its state.
- [ ] `verify ui` of the result list at 1440 and 820, light and dark.
