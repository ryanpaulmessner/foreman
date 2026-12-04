## Summary

Third ticket of the epic "recovery after a restart": the board detects a tmux restart and shows the banner.

```mermaid
stateDiagram-v2
  [*] --> offered: a tick finds a restart with live sessions
  offered --> dismissed: Dismiss
  offered --> expired: 24 h pass
  offered --> offered: a second restart adds its sessions
```

- **Detection, in the monitor's tick:** the pane and window listings now carry the tmux server's start time, and the board stores it per socket. A later start time ends every live session on that socket that was claimed before the server started, with the end reason `restart`. No server with two or more live sessions is also a restart; with one session it stays "pane gone". A tmux error ends nothing and stores nothing. The check adds no tmux command.
- **Batch:** the ended sessions go into one stored batch (two declared machines, batch and row). At most one batch is open (a partial unique index). An unused batch closes after 24 h.
- **Banner, on Sessions only:** one row per session (name, kind, agent and model, ticket, what it was doing), default checks, Dismiss. Not checked: idle for more than 24 h, or Pi on a paid model. No checkbox, with the board's reason text: a session that cannot resume. Resume is shown off: the next ticket wires it.
- A session ended by a restart is not marked seen or Done in that tick.
- Migration: three new tables (`tmux_servers`, `restart_batches`, `restart_batch_rows`). Reversible; older code never reads them.

## Evidence

- **Before:** after a tmux restart every session ended one by one as "pane gone", with no list. **After:** a real restart of a scratch tmux server gave the banner within 2 s: 5 rows, 3 checked, the paid build not checked, one with its reason.
- Detection tests with a fake tmux runner cover each rule, a claim made while tmux is read, and a board launch that starts the server itself.
- 507 web, restart, batch and monitor tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Run the migration before the new monitor runs. The first tick after the deploy only stores each server's start time. The part to watch: this code ends session rows; it never starts one.
