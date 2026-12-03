# Ticket breakdown: Recovery after a restart

Spec: `docs/specs/session-recovery.md` (approved 2026-12-02). Design pack: `docs/specs/session-recovery.design.md`. Draft epic: `draft:session-recovery`.

Nothing is published yet. Each ticket is one Pi build in its own worktree.

## Tickets

1. **Store why a session ended and what it was doing**
   - Blocked by: none.
   - Delivers: the end reason (stopped, parked, exited, pane gone, restart) and the state just before the end on the session row; the ended page's header uses the reason ("Ended 5 min ago. The pane closed."). In this ticket "restart" is not detected yet: a vanished pane gets "pane gone". Covers decisions 1 and 9.

2. **Save the last screen while a session runs and when its agent exits**
   - Blocked by: 1.
   - Delivers: the monitor saves the last 200 lines of each live session at most one time per 60 s, only when its output changed; the board's two launch lines call `foreman session capture` when the agent exits; that call ends a default-server session with the reason "exited". The ended page shows "Screen from <time> ago" and its source. Covers decisions 7 and 8.

3. **Builds save their last screen on exit (skills repo)**
   - Blocked by: 2.
   - Delivers: the `pi-window` launcher calls `foreman session capture` right after Pi exits. Filed in the skills repo (`sk-`) and attached to this epic.

4. **Detect a restart and show the banner**
   - Blocked by: 1.
   - Delivers: the board remembers each tmux server's start time; a new server, or no server with two or more sessions ending together, gives those sessions the reason "restart" and makes one batch; the Sessions page shows the banner with the list, the default checks (not checked: idle for more than 24 h, paid model; no checkbox: cannot resume, with the reason), and Dismiss. The batch closes after 24 h. The Resume button is there but off until ticket 5. Covers decisions 2, 3 and the offered, dismissed and expired rows of the state table.

5. **Resume from the banner**
   - Blocked by: 4.
   - Delivers: the button resumes the checked sessions one at a time, the main coordinator first, then coordinators, then builds; the next one starts when the one before left "starting", failed, or 60 s passed; a Pi build resumes on its stored model, pinned; a session that already runs is skipped; each row shows its result; a board restart in the middle continues with the rows that are left; a second tmux restart closes the batch as interrupted and offers a new one. Covers decisions 4, 5 and the rest of the state table.

6. **A real restart on a test socket**
   - Blocked by: 2, 5.
   - Delivers: the outside check: real Claude and Pi sessions on a separate tmux socket, `tmux kill-server` on that socket only, then the banner resumes them and each agent continues its conversation; each ended page showed a screen at most 60 s old. Evidence in the ticket's folder. Ryan's live sessions are not touched.

## Order

1 → 2 and 4 in parallel → 3 after 2, 5 after 4 → 6. Ticket 1 can start now. This epic does not need the session status work.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
