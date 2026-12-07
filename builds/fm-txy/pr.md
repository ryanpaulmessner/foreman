## Summary

A bug fix: since the live board was updated, a Pi build in a foreman worktree was marked ended on the live board about 90 s after launch, while it still ran.

- **Cause:** one test runs a coordinator launch line directly with `/bin/sh`, with the whole environment of the build pane. The fake agent exits, and the line then runs the real `foreman session capture` for the build's own pane against the live board. The board saved that screen as an exit capture and ended the build's row.
- **Fix in the suite:** before any test runs, the environment is made safe: the board URL points at a dead address, the token, pane and identity variables are cleared, the spool fallback points at a database that does not exist, and `SHELL` is `/bin/sh` so a launch line cannot load the shell profile again. Every process and tmux pane a test starts inherits this.
- **Fix on the server:** an exit capture is saved, and ends a row, only when the request comes from the row's own pane on the row's own tmux server. Other requests get a 422 and save nothing.
- Real sessions the board starts still save their exit capture and end as before.

## Evidence

- A trap listener in place of the board: the base suite sent 7 `session_capture` calls and nothing else; after the fix a full suite sent 0 calls.
- Scratch board: before the fix one test run ended a registered row; after the fix a full suite run from a registered pane left the row live, with no capture and no spooled event.
- New tests: the suite environment is safe and a CLI call through the launch form fails closed; the server refuses a capture that is not from the row's own pane.
- Touched suites in my own run on the tree merged with main: 62 tests, 1 failure, which is on main's known list (the renamed-window liveness test on macOS). Full suite: no new failures against the base.
- No page file changes.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

A session whose agent exits before the board has stored its pane id now gets no exit capture. Before, a row with no pane id was accepted by name.
