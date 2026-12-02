---
id: fm-0ko
title: "Forge credentials: re-read the gh token when it is missing instead of only at boot"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-24
closed: null
close_reason: null
---

Foreman.Forge.Credentials (lib/foreman/forge/credentials.ex) runs 'gh auth token' once in init with a 5 s timeout and keeps nil forever if it fails (for example under high machine load at boot). Every push and Week PR read then fails with :credentials_or_remote until the board restarts. Seen 2026-11-24: work-yd6.18 push cards b195fb65 and 069278fb failed; board.log shows 'Week PR history read failed for work: :credentials_or_remote'. A board restart fixed the token. Fix: retry the read on a nil token (with backoff), and surface a missing token on the board instead of a generic push failure.
