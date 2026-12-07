---
id: fm-eww.6
title: "A session that ended in a restart keeps its old pane id, so the single Resume can refuse"
type: bug
status: closed
priority: 2
parent: fm-eww
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-07
close_reason: "Merged in PR 75 (3e46f78). Try-it answered Works on 2026-12-07."
---

Found on 2026-12-04 in the build of fm-eww.4. The single Resume of a session that ended in a restart can refuse with "Its old pane is still open", because the stored pane id can be listed again on the new tmux server. The banner clears the id before its own start (AgentSessions.forget_restart_pane/1). Clearing it in AgentSessions.end_in_restart/2 fixes both paths.

## Acceptance
- [ ] A session ended by a restart has no stored pane id.
- [ ] Test: after a restart where a new pane gets the same id, the single Resume starts the session.
