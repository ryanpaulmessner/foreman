---
id: fm-ua3.8
title: "foreman ask: non-zero exit on refusal or warning, always print the id"
type: task
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-16
closed: null
close_reason: null
---

Harness audit (~/dev/work/notes/doc-cleanup-2026-11-16/done-E.md (Handoffs) and skills.md). `foreman ask` exits 0 on refusal and a plain spooled ask omits the request id. Exit non-zero on refusal and on warning, and print the id whenever one exists.

- [ ] Refusal exits non-zero with the code
- [ ] Spooled ask prints its id and a warning, non-zero exit
- [ ] foreman skill outcome text updated

## Notes
- 2026-11-16 user: Also: foreman wait on an open_pr request printed JSON with raw control characters (from the PR body), which jq rejects ('control characters from U+0000 through U+001F must be escaped'). Seen 2026-11-16 on request cae9e995. Wait output must be valid JSON.
