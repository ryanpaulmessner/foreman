---
id: fm-w7e.6
title: "One hour of the board's status against the real panes"
type: task
status: open
priority: 2
parent: fm-w7e
blocked_by: ["fm-w7e.4","fm-w7e.5"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: null
close_reason: null
---

Spec: `docs/specs/session-status.md`. Design pack: `docs/specs/session-status.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

The outside check of the spec: one hour of the board against the real panes.

- For one hour of normal work, record the board's status of 5 live sessions (at least one Claude session with no hooks, one board-launched Claude session and one Pi build) and compare with a look at each pane at 12 random times. Give each difference a named cause.
- Measure on real sessions: idle within 10 s of the end of a Claude turn; working within 5 s of a start; waiting within 5 s of a Bash permission dialog on a no-hooks session; a Pi confirm prompt shows "Waiting on you" within 5 s with no `pi-wait` running.
- Put the table and the timings in this ticket's evidence folder.

## Acceptance

- [ ] 60 comparisons recorded; all agree, or each difference has a named cause and a follow-up ticket when it is a bug.
- [ ] The four timings are recorded and inside their limits.
- [ ] fm-3c3.5 is closed with a reason that names this evidence.

## Notes
- 2026-12-02 claude: Also waits on skills ticket sk-uya (Pi builds report their state); a cross-repo edge cannot be a blocked_by.
- 2026-12-07 claude: 2026-12-07: part 1 done on the live board: 60 comparisons, 59 agree, 1 differs (fm-w7e.9). Report: builds/fm-w7e.6/report.md. The four timings are still to do, on scratch sessions.
