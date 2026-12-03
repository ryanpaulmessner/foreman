# Ticket breakdown: Sessions attention

Spec: `docs/specs/sessions-polish.md` (approved 2026-12-02). Design pack: `docs/specs/sessions-polish.design.md`. Draft epic: `draft:sessions-polish`.

Nothing is published yet. Each ticket is one Pi build in its own worktree. The "Done" tickets wait for the session status work (`fm-w7e.2`); pins and card snooze do not.

## Tickets

1. **Pins**
   - Blocked by: none.
   - Delivers: a pin button on a session row (Tree and Grid), the "Pinned" group above the strip in pin order, stored on the board; a pinned ended session stays in the group for 7 days. `verify ui`. Covers decision 4.

2. **Snooze a card**
   - Blocked by: none.
   - Delivers: the snooze table and machine; the Snooze action on an open card with 1 hour, Tonight and Tomorrow; the "Snoozed until <time>." line with Undo; the folded "Snoozed <n>" group with Wake; snoozed cards left out of the list, the inbox number, the page title, the request drawer, the notifications and the Sessions strip, and still shown as pending on ticket pages; early wake when the agent replies or updates the card; one "Back from snooze" notification; snoozes kept over a board restart. `verify ui`. Covers decisions 5 and 7.

3. **The board knows what you have seen**
   - Blocked by: `fm-w7e.2` (session status).
   - Delivers: the monitor reads the tmux clients of both servers (active pane, focus, last activity); the session page reports focus as well as visibility; one pure function decides "seen"; the seen time is stored. Nothing shows yet. Covers decision 2.

4. **"Done" on the Sessions pages**
   - Blocked by: 3.
   - Delivers: the finish time; the "Done" badge with "finished <time> ago" on tree rows, grid cards and the session page; the strip "Waiting on you <n> · Done <m>"; "Mark as seen" and "Mark as not seen"; a folded coordinator's "<n> waiting · <m> done" and its opening by itself when a build waits on Ryan; the first idle after a resume is not "Done". `verify ui`. Covers decisions 1 and 3.

5. **Snooze a session**
   - Blocked by: 2, 4.
   - Delivers: the Snooze action on a Working, Done or Idle row; the folded "Snoozed <n>" group under the tree with Wake; no "Done" mark while snoozed; early wake when the session starts to wait on Ryan; no session snooze for a session that waits. `verify ui`. Covers decision 6.

6. **A notification when a coordinator finishes**
   - Blocked by: 4.
   - Delivers: "<session> finished" on the macOS and browser channels, 5 s after a coordinator becomes "Done" and only if it still is; for a build only when its coordinator is not live; one per finish, also after a reload or a board restart; a browser click opens the session page; `board.finish_notifications = false` turns it off; none for a snoozed session until it wakes (needs ticket 5 for that rule; until then no session can be snoozed). Covers decision 8.

7. **Half a day of real use**
   - Blocked by: 5, 6.
   - Delivers: the outside check: Ryan's note of each wrong "Done" mark (shown for a session he had seen, or missing for one he had not) over half a day; target no more than one wrong mark in ten. Evidence in the ticket's folder, and a follow-up ticket for each cause found.

## Order

1 and 2 can start now, in parallel. 3 → 4 after `fm-w7e.2`. Then 5 and 6 in parallel, then 7.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
