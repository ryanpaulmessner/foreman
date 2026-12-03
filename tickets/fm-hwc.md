---
id: fm-hwc
title: "Board drops CLI requests for a few seconds several times an hour"
type: bug
status: open
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-04
closed: null
close_reason: null
---

Seen 2026-11-04 afternoon, five times in about 3 hours: `foreman ask` returned "foreman unavailable; event spooled for replay" or "foreman and spool unavailable; event not saved", while Needs you loaded a few seconds later. Once the "not saved" ask was in fact saved (a5ebb5b6); once it was not (cce5d236). Cards spooled earlier landed late, so a retry loop could post a duplicate (704e2ae8, withdrawn).

Suspects, not checked: the code reloader recompiling after merges into ~/dev/foreman; Postgres near max_connections (282/300 at one point, mostly other worktrees' test databases); the new lifecycle writes (one UPDATE per working session per 3 s tick).

## Acceptance
- [ ] Root cause found and named (board log, Postgres stats).
- [ ] "event not saved" is only printed when the request is really not saved (test).
- [ ] No CLI request fails during a normal hour with 10 working sessions (measured).

## Notes
- 2026-11-05 claude: 2026-11-05 18:29: ask review_ui printed 'foreman and spool unavailable; event not saved' but request 687c8bbb was saved and pending in approval_requests. The warning is wrong in this case too; the board answered 200 at the same time.
- 2026-12-02 claude: 2026-12-02 first log pass (foreman coordinator): board.log has 779,134 Sent lines; 77 took 1 s or more and 31 took 2 s or more. So the board itself is rarely slow: most unavailable warnings do not come from a slow handler. 24 DBConnection.ConnectionError (connection closed) lines; no Compiling lines in this log. The log has no timestamps, so drops cannot be matched to a time yet. Next: check the client side (CLI start and 2 s receive timeout under machine load, Bandit accept queue) and add timestamps to the log.
- 2026-12-02 claude: 2026-12-02 16:00 live case (foreman coordinator): three writes in a row (withdraw, epic create, epic spec) printed foreman and spool unavailable; event not saved, and all three were saved (checked in approval_requests and epics). At that time: load average 12; GET /week took 6.8 s; board.log shows Sent 200 in 16508ms for one POST; Postgres had 267 of 300 connections, almost all idle connections of ReportSystem preview databases (14 each, about 16 previews) and one test database (39); two board transactions sat idle in transaction for 4 s on pg_advisory_xact_lock; fseventsd used 98% CPU. So the cause is machine load plus the 2 s CLI limit, and the spool fallback fails because its own 1 s Postgres connect also times out.
- 2026-12-03 claude: 2026-12-03: two more facts. (1) The board log has 4 SessionMonitor crashes with Postgres 40P01 deadlock_detected in AgentSessions.observe_output (agent_sessions.ex:316): the monitor's row update and a command's advisory lock wait on each other; the supervisor restarts the monitor. (2) Today, with 4 Pi builds running tests, 7 of 9 board writes from the coordinator printed 'foreman and spool unavailable; event not saved' while the board saved them (a POST took 2589 ms).
