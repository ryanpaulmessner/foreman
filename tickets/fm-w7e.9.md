---
id: fm-w7e.9
title: "Status check: one look where a Claude pane held esc to interrupt and the board said idle"
type: bug
status: open
priority: 2
parent: fm-w7e
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: null
close_reason: null
---

Found on 2026-12-07 in the one-hour check (builds/fm-w7e.6/report.md). Session app-watch, 17:44:21 and 17:44:31: the last 30 pane lines held "esc to interrupt" and a prompt box; the board said idle (signal screen) from 17:44:17 on. 59 of 60 comparisons agreed. Cause not known: the check matched the phrase anywhere in the last 30 lines, the board only in the footer under the prompt box, so it can be conversation text; or the board read idle while a turn or a background task ran.

## Acceptance
- [ ] The case is reproduced or ruled out: a Claude pane with a running background task, and a pane whose text quotes the phrase, each compared with the board on a scratch session.
- [ ] If the board is wrong: a rule fix with a test. If the check was wrong: closed with that reason.
