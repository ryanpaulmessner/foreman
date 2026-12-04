---
id: fm-jsa.5
title: "Send message on the session page waits and sends"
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
closed: 2026-12-04
close_reason: "Merged in PR 64 (5221ace); try-it answered Works"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

Send message on the session page waits and sends. Mockup: https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe.

- Send is on for every live session (today: only idle or waiting on a question).
- When the session cannot take the message yet: under the box, "Waiting to send: <session> is working." with Cancel; the box is off until the message is sent or cancelled; one waiting message at a time.
- Sent: "Sent <time> ago." for 10 s, then the empty state. The other result lines are the same as on the card.

## Interfaces

Consumes: `enqueue` and the message end states from ticket 3.

## Acceptance

- [ ] Send on a working session shows the waiting line; the text is typed when the session is idle with an empty box.
- [ ] Cancel removes the waiting line and puts the text back in the box.
- [ ] One LiveView test per state: empty, waiting, sent, sent not started, not entered, session ended.
- [ ] `verify ui` at 1440 and 820, light and dark, before and after.
