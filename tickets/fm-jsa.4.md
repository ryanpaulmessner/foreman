---
id: fm-jsa.4
title: "Ask on a card waits and sends"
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
close_reason: "Merged as PR 59 (9ebb867); try-it answered Works 2026-12-04"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

Ask on a card waits and sends (replaces fm-zgd.17.6; card copy from Ryan's card e144ba3b). Mockup: https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe.

- Ask puts a card-question message in the queue. When the session cannot take it yet, the card shows an info line "Waiting to send: <session> is working." with Cancel. Cancel puts the text back in the box. One waiting question per card.
- When it is sent, the question shows in the card thread, as today.
- Result lines: "Sent. <session> did not start to work on it." with Focus terminal; "Not sent: <session>'s prompt had other text. The question is in its prompt box without Enter." with Focus terminal (error style); session ended: today's ended-session copy with the text in the copy field.
- A waiting question is cancelled when its card is answered or closed, and the thread says "Not sent: the card was answered first."
- The held state is stored in the queue, so a reload and a board restart keep it. The page-only card-ask state is replaced by it.

## Interfaces

Consumes: `enqueue` and the message end states from ticket 3.

## Acceptance

- [ ] Ask on a card from a working session shows the waiting line and Cancel (LiveView test). Baseline: red "The question was not sent".
- [ ] The question is typed one time when the session becomes idle with an empty box, and shows in the thread.
- [ ] Cancel returns the text to the box; nothing is typed.
- [ ] A reload keeps the waiting line.
- [ ] Each result line shows with its copy (one test each), including the card-answered case.
- [ ] `verify ui` of the card states at 1440 and 820, light and dark, before and after.
