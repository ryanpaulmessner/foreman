## Summary

Three fixes in the epic "recovery after a restart", found in the check with real Claude and Pi sessions.

- **A resumed build goes back into its coordinator's window.** After a tmux server restart, the board had no pane id for a coordinator that the board started, so a resumed Pi build got its own window. The board now finds the live coordinator pane by its session tag, in the coordinator's board window when one is recorded.
- **A session that ended in a restart no longer keeps its old pane id.** The id is cleared in the same update that ends the session, so a new pane that gets the same id is not taken for the old session.
- **The restart banner shows a harness without a model as the harness alone.** A row read "claude ·" with nothing after it; it now reads "claude". A row with a model still reads "harness · model".

No migration. Rows that ended in a restart before this change keep their pane id.

## Evidence

- Resume, restart and banner tests: 580 pass in my own run on the tree merged with main.
- Headless walkthrough on a scratch tmux server: three sessions are offered, "Resume 3 sessions" resumes them 1 of 3 to 3 of 3, and the resumed build is a pane in the coordinator's window.
- `verify ui` at 1440 and 390, light: clean; the coordinator row reads "claude", the other rows read "harness · model".
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

The pane lookup runs only for a live board coordinator with no pane id and a Pi build on the default server. The banner change is text only.
