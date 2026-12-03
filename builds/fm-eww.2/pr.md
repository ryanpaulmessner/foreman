## Summary

Second ticket of the epic "recovery after a restart": the board keeps each session's last screen.

```text
monitor tick, per live session
  Claude pane: reuse the screen the status reader captured on this tick (no second capture)
  Pi or shell pane: capture only when a save is due (first observation, or 60 s passed and the output changed)
  save when: no screen saved yet, or 60 s since the last save and the output changed
  never replace a screen saved at exit, Stop or Park; at most 200 lines

board launch lines: after the agent command, `foreman session capture`
  -> the screen is saved "when the agent exited"; a default-server session ends with reason exited,
     and the pane's press-enter line still shows

ended session page: the saved screen, then "Screen from <time> ago" and where it came from
```

The saved capture is read from the database one time per session and kept in memory. Saves write `session_captures` outside the session row's transaction. No schema change.

## Evidence

- **Before:** an ended session's page is often empty ("No output was saved for this session.").
  **After:** 413 focused tests pass on the pushed commit (main merged in). Cost tests: ten idle sessions over ten minutes cause no save; ten sessions over 100 ticks cause 10 capture reads; a working Pi session over 100 ticks causes 5 captures (`builds/fm-eww.2/report.md`).
- Found by the build after the merge of main and fixed with a test: the status reader and this work used one internal name for two different times.
- Ryan answered the try-it card "Works" on 2026-12-03, on this commit.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Changes the two board launch command lines (a capture call after the agent exits) and the monitor's per-tick work.
