## Summary

Fourth ticket of the epic "recovery after a restart": the restart banner's Resume button resumes the checked sessions.

```mermaid
stateDiagram-v2
  [*] --> offered: a tick finds a restart with live sessions
  offered --> resuming: Ryan presses Resume
  offered --> dismissed: Dismiss
  offered --> expired: 24 h pass
  resuming --> resuming: a row finishes, rows are left
  resuming --> done: the last row finishes
  done --> dismissed: Dismiss, or 24 h pass
  resuming --> interrupted: tmux restarts again (a new batch is offered)
  done --> interrupted: tmux restarts again (a new batch is offered)
```

- **A runner on the worker side** looks at the resuming batch each second. It reads only stored state, so a board restart in the middle continues where it stopped.
- **Order and pace:** the main coordinator, then other coordinators, then builds. At most one row is "starting". The next row starts when the one before left "starting", failed, or 60 s passed, and not less than 2 s after it.
- **A row starts at most one time.** It is stored as "starting" before its launch, under the batch lock, and nothing moves it back to waiting. A partial unique index allows one starting row for each batch.
- **The start is the existing single Resume, unchanged.** A Pi build with a stored model resumes on that model through the existing model-resume steps, which pin the model and then type "continue".
- **Skips and failures:** an unchecked session never starts. A session that already runs is "Skipped: already running". A failed coordinator does not stop its builds. A tmux error never fails a row by itself; the 60 s rule decides.
- **A second tmux restart** closes the batch as interrupted and offers a new one with the sessions that ended in that restart.
- **Banner:** Resume is on when one or more rows are checked. While resuming, each chosen row shows its result ("Waiting", "Starting…", "Resumed", "Not resumed: <reason>", "Started, not confirmed", "Skipped: already running") and the line reads "Resuming <i> of <k>…". When done, the line shows the counts and Dismiss.
- **A fix on the way:** a session that ended in a restart kept the pane id of the old tmux server, and a new server can give that id to another pane. The runner clears it before its start; without that the Resume refused with "Its old pane is still open".
- Migration: one nullable column `started_at` on the batch rows and the partial unique index. Reversible; older code never writes "starting".

## Evidence

- **Before:** the banner listed the sessions and Resume was off. **After:** on a scratch tmux server with stand-in agents, a real restart was found, nothing started before the press, and the rows resumed in order two to three seconds apart (main 14:49:29, epic 14:49:31, build 14:49:34).
- **Board restart in the middle:** the board was stopped while a coordinator was "starting". The new board marked it resumed without a second start and went on with the builds. Each session had one pane.
- **Second tmux restart:** the batch became interrupted, a new one was offered, and nothing more started.
- A property test checks after each step: no start before the press, no unchecked row started, one starting row at most, the kind order. It fails on each of three planted faults.
- 612 runner, batch, banner and web tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Pages checked at 1440, 820 and 390, light and dark.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This code starts agent sessions in tmux, and a Pi build can be on a paid model. Guards: nothing starts before the press, paid-model sessions are not checked by default, and a row starts one time only. Run the migration before the new code. The parts to watch: a pass that fails is logged and tried again on the next tick, and the rows of an interrupted batch that still waited are not offered again; those sessions keep their own Resume.
