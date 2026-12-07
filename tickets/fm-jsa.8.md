---
id: fm-jsa.8
title: "The half-sentence check on real sessions"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: ["fm-jsa.4","fm-jsa.7"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-07
close_reason: "Merged in PR 78. Real runs: builds/fm-jsa.8/report.md."
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The outside check of the spec, on real sessions.

- With a real Claude session and a real Pi build: type half a sentence in the pane, press Ask on its card, finish the sentence by hand and send it, and see the question arrive after that turn, not inside the sentence.
- With a coordinator and its build: `foreman send` while the build works, and see the text arrive when the build stops.
- Record both as a video in this ticket's evidence folder.

## Acceptance

- [ ] The two runs are recorded for Claude and for Pi, and each question arrived one time, after the hand-typed turn.
- [ ] fm-zgd.17.6 is closed with a reason that names this evidence.
