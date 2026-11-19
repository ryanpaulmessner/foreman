---
id: fm-ua3.16
title: "CLI reports a missing or rejected board token as 'foreman unavailable'"
type: bug
status: open
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-19
closed: null
close_reason: null
---

## What happens
Three coordinators (work-69, browser-tests, work-a8) got "foreman unavailable" / "foreman and spool unavailable" while /sessions returned 200. browser-tests found board writes only work through `zsh -i -c`.

## Cause (reproduced 2026-11-19)
- `FOREMAN_TOKEN_FILE` and `FOREMAN_URL` are exported only in `~/.zshrc.local`, which only interactive zsh reads. A process started without an interactive parent (`env -i ... zsh -c`, some pane launches) has no token path.
- `CLITransport.http/2` turns `AgentToken.read()` returning `{:error, :token_unavailable}` into `{:error, :unavailable}`, and `classify/1` sends any status other than 200/409/400/404/422 (401, 403, 413, 5xx) to `:unavailable` too. So a missing token, a wrong token and a real outage print the same warning.
- Repro: `env -i HOME=$HOME PATH=$PATH foreman show fm-ua3.14 --json` prints `{"warning":"foreman unavailable; read was not queued"}` with the board up.
- Separate cause of the same words: timeouts under load (fm-ua3.14).

## What to build
- A missing token path or unreadable token file gives its own warning naming `FOREMAN_TOKEN_FILE` (never the path contents), with an `error` code such as `token_missing`.
- 401/403 give `token_rejected`; 413 gives `payload_too_large`; other 5xx keep `unavailable` but include the status.
- Writes still spool in all of these cases, so nothing is lost; only the wording and `error` change.
- Update the foreman skill outcome notes if the codes are new.

## Not in this ticket
Moving the exports to a file non-interactive shells read is Ryan's config change.

## Acceptance
- [ ] No token env: the warning names the missing token, not an outage
- [ ] 401 from the board: `token_rejected`
- [ ] Board down: the warning is unchanged
- [ ] Tests for each case in the transport tests
