---
id: fm-dva
title: "Prod escript crashes without DATABASE_URL"
type: chore
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-06
closed: null
close_reason: null
---

Found by the fm-qpm.1 build. MIX_ENV=prod mix escript.build builds, but every command crashes: the escript evaluates config/runtime.exs, which raises when DATABASE_URL is missing. The documented CLI build is dev mix escript.build. Either make runtime.exs skip the DB check for the escript, or document the dev build as the only CLI build.

## Acceptance
- [ ] Either a prod-built escript runs foreman doc path and foreman ready with no DATABASE_URL, or the README says the CLI is built with MIX_ENV=dev and why.

## Notes
- 2026-12-08 claude: 2026-12-07: hit on the live machine. deploy/board-update --cli installed the prod escript and every foreman call crashed for about 3 min. See the new deploy script ticket.
