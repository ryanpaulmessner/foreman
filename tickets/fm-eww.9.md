---
id: fm-eww.9
title: "Session recovery spec: say 60 s plus one tick for the age of the last screen"
type: task
status: open
priority: 2
parent: fm-eww
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: null
close_reason: null
---

Found on 2026-12-07 in the real restart check (builds/fm-eww.5/report.md). The spec says the saved screen is at most 60 s older than the restart. The real runs showed up to about 63 s: the 60 s interval plus one board tick. Ryan answered the card: pass as is. Change the wording in docs/specs/session-recovery.md to 60 s plus one tick. Coordinator work, not a build (builders do not edit specs).
