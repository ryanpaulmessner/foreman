---
id: fm-vg2
title: "ask review_ui with a large --video times out (2s) and drops the card while printing a request id"
type: task
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-23
closed: null
close_reason: null
---

Found 2026-11-23 by the IHS filter-redesign coordinator. `foreman ask review_ui ... --video <6.3 MB webm>` printed {request_id, warning: 'foreman and spool unavailable; event not saved'} twice. No approval_requests row was made, and `foreman wait <id>` said not_found. The CLI posts with receive_timeout 2_000 (lib/foreman/cli_transport.ex:82), and the spool falls back with a 1 s Postgres timeout. A 0.6 MB copy got 'event spooled for replay', and the card appeared. Fix idea: a longer receive timeout for review_ui with media, or send the video path and let the board read the file. Also say clearly in the output that no card exists when the event is lost.
