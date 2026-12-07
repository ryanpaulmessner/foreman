---
id: fm-eww.5
title: "A real restart on a test socket"
type: task
status: closed
priority: 2
parent: fm-eww
blocked_by: ["fm-eww.2","fm-eww.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-07
close_reason: "Check passed three times on tmux socket real-restart-scratch: banner within 4 s, one press resumed a real Claude coordinator and a real Pi build, each answered with its code word; saved screen 21-61 s old (Ryan: Pass as is). Evidence builds/fm-eww.5/evidence. No code change."
---

Spec: `docs/specs/session-recovery.md`. Design pack: `docs/specs/session-recovery.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

the outside check: real Claude and Pi sessions on a separate tmux socket, `tmux kill-server` on that socket only, then the banner resumes them and each agent continues its conversation; each ended page showed a screen at most 60 s old. Evidence in the ticket's folder. Ryan's live sessions are not touched.

## Acceptance

- [ ] Run on a separate tmux socket with a scratch board; Ryan's live tmux servers are not touched (the command line in the evidence shows the socket).
- [ ] After `tmux kill-server` on that socket: the banner lists the sessions within two ticks; Resume brings back a Claude coordinator and a Pi build, and each continues its conversation.
- [ ] Each ended page showed a screen at most 60 s older than the restart.
- [ ] The evidence (a short video or screenshots and the commands) is in this ticket's evidence folder.
