---
id: fm-w7e.7
title: "Session page says Live, updated 30 min ago for a Pi build whose screen changes"
type: bug
status: closed
priority: 2
parent: fm-w7e
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-08
close_reason: "Merged in PR 80. Try-it answered Works on 2026-12-07. Not live until the next board update."
---

Found on 2026-12-07 in the real check (builds/fm-jsa.8/report.md, finding 4). The line #session-live-line uses last_seen_at. A Pi build updates that only on session register, so the line shows an old time while the screen changes all the time.

## Acceptance
- [ ] The line uses the newest of the last report and the last screen change.
- [ ] Test with a session that has only screen changes.
