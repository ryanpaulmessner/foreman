---
id: fm-ua3.14
title: "CLI says an ask was not saved when the board saved it (2 s reply timeout)"
type: bug
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-18
closed: null
close_reason: null
---

Found 2026-11-18 by the ai-chat session (via work-64).

`foreman ask decision work-p8x.63 ... --json` printed `{"request_id":"045ee817-...","warning":"foreman and spool unavailable; event not saved; agent may continue"}`, but the request was saved and later answered. The same happened for 0409d976 (so work-p8x.63 got a duplicate card) and two work-p8x decisions that morning.

Cause: `Foreman.CliTransport` gives the board 2 s to reply (`receive_timeout: 2_000`) and the Postgres spool 1 s. During load spikes (load average 6-7) the board saves the request but answers late, so the CLI reports a loss that did not happen. Server-side "Sent" times in board.log stayed under 2 s, so the delay is in queueing or the client.

Fix to decide: for asks (decisions, not telemetry), allow a longer reply timeout, and/or after a timeout check whether the request_id exists before saying "not saved", and word the warning as "unknown: check with foreman wait <request_id>".

Acceptance:
- [ ] An ask whose reply arrives after the old timeout but is saved reports the request as saved (or unknown with the wait hint), never "not saved".
- [ ] Telemetry sends keep their short cap.
