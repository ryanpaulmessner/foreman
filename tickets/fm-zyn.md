---
id: fm-zyn
title: "A hung git fetch stops all GitHub reads on the board"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-10
closed: null
close_reason: null
---

Found 2026-12-10 while closing out the Mermaid upgrade.

The config reload job runs git fetch over SSH for each repo. SSH to GitHub hangs on this Mac (ssh-add -l also hangs), and ConnectTimeout does not cover a hung SSH agent, so the fetch never returns. Each hung fetch keeps one slot of the external_reads queue. With four hung fetches of the ReportSystem repo (children of the board port process, 65 to 105 minutes old) the queue ran no job after 21:31:51 UTC: forge sync, config reload and week history all wait as available. Effect: the board does not learn about new pull requests, so ask merge is refused with not_found, and merged PRs do not move tickets.

Fix to consider: a hard time limit on every external command of the reader jobs (kill the OS process on timeout), and a Settings line when the reader queue has run nothing for N minutes.

Orphans from the board instance before the 15:52 restart also remain (parent 1, over a day old).
