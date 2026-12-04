---
id: fm-jsa.1
title: "Read the text in the prompt box (Claude and Pi)"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 41; try-it and merge cards answered"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The prompt checks return the text in the prompt box (the reader half of decision 3). Nothing on the board changes in this ticket.

- Today the Claude check and the Pi check answer only "empty" or "not empty". Each gets a reader that returns the text in the prompt box, with rows joined, or "cannot read" when the screen does not show a prompt box (a dialog, a transcript viewer, a picker).
- A compare function: two texts are equal when they match after rows are joined and each run of spaces and line breaks counts as one space.
- Saved real screens for Claude Code and for Pi: an empty box, a short draft, a text of about 1900 bytes that wraps over several rows, a permission dialog, a question with options. Capture them from real panes.

## Interfaces

Produces: `box text` readers for Claude and Pi (result: the text, empty, or cannot read) and the compare function, used by the typing function ticket.

## Acceptance

- [ ] For each saved screen the reader returns the expected text, empty, or cannot read.
- [ ] A 1900-byte text typed into a real Claude prompt and a real Pi editor is read back equal by the compare function (saved screens).
- [ ] The existing empty-prompt checks give the same answers as before on all saved screens.
