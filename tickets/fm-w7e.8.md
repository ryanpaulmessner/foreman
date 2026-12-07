---
id: fm-w7e.8
title: "Live line on the session page can lag in a long Working stretch: output_at is written only on a status change"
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

Found on 2026-12-07 in the build of fm-w7e.7 (builds/fm-2a4.11/report.md, Spec, open). The Live line now uses the newest of report_at, output_at and last_seen_at. output_at is written only when the status decision changes state, signal or rule, or by a hook; observe_output/3, which writes on every mark change, has no caller in lib. So in a long Working stretch with no report the line shows the start of the stretch. Read from the code; not run against a live Pi build. The same last_seen_at problem is in the "cannot read this pane" note (session_live.ex, Status from <time>). A fix needs a write (for example output_at at most once per N seconds), with care for the known 40P01 deadlock.

## Acceptance
- [ ] Decision recorded: write output_at more often, or accept the lag.
- [ ] If written: at most one write per session per N seconds, with a test.
- [ ] The "cannot read this pane" note uses the same time.
