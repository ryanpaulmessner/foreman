---
id: fm-uo5.3
title: "Foreman previews through devserve"
type: task
status: closed
priority: 2
parent: fm-uo5
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-13
close_reason: "PR #31 merged (73726b0); deployed"
---

## What to build
Spec decision 8. Register the foreman app in devserve (operator approval is given by the spec approval). A foreman preview runs the web role only (no worker), uses its own database and port, and has stub claude and pi first on PATH, as the fm-9mm.24 preview did by hand. Anything foreman needs for the app contract (a seed entry point, env) lands in the foreman repo.

## Acceptance
- [ ] Spec check 9: `devserve up` in a foreman worktree prints a URL that serves the board; the preview environment shows the web role and stub agents first on PATH.
- [ ] `devserve down <unit> --drop-db` removes it cleanly.
