# Ticket breakdown: Sessions navigation

Spec: `docs/specs/sessions-navigation.md` (approved, card ed69a873). Design pack: `docs/specs/sessions-navigation.design.md`. Draft epic: `draft:sessions-navigation`.

Nothing is published yet. Each ticket is one Pi build in its own worktree, apart from ticket 6. Only ticket 5 waits for other epics.

## Tickets

1. **One shared pane reader for the output tab and the peek**
   - Blocked by: none.
   - Delivers: the reader's timer, capture and save steps move out of the session page to one shared place; the session page's output tab uses it and behaves as before (its tests pass unchanged). Nothing new shows. Covers the reader part of decision 1.

2. **Peek panel**
   - Blocked by: 1.
   - Delivers: the panel with its own process on the board; the header (badge, status line, name, kind, "from <coordinator>", Open page, Focus terminal, Close); live output one time per second while open and visible; the ended, loading, tmux error and not-found states; Peek buttons on tree rows, grid cards and the "Waiting on you" strip; the "Asked by" name on a card opens the peek; `peek=<id>` in the address on Sessions and Needs you; Esc, Close and click outside; the panel machine with its "nothing open" and "peek open" states. `verify ui`. Covers decision 1 and the peek rows of decision 4.

3. **Keys, the highlight and the key list**
   - Blocked by: 2.
   - Delivers: the key table and the key handler (no key acts while a text box has focus, apart from Esc); `j`, `k`, Enter and Space on Sessions and Needs you with a visible highlight; `g` and a letter; `n` for the next pending card; `?` and the key list made from the same table; one Esc order for the new panels, the request drawer, the ticket sheets and the Needs you document panel. `verify ui`. Covers decision 2 and the key list rows of decision 4.

4. **Go-to picker**
   - Blocked by: 3.
   - Delivers: `/` and Cmd+K or Ctrl+K; the list (sessions that wait, work or are idle, then pending cards, then pages); the text filter with matched letters marked; the `w`, `k`, `i` status chips; Up, Down, Ctrl+N, Ctrl+P, Enter, Shift+Enter, Esc; the picker over a peek; the list kept current while open. `verify ui`. Covers decision 3 and the picker rows of decision 4.

5. **"Done" in the keys, the picker and the peek**
   - Blocked by: 4, `fm-2a4.4` ("Done" on the Sessions pages).
   - Delivers: `n` goes on to the Done sessions after the last card; the picker gets its Done group and the `d` chip; 2 s on a peek in a focused tab counts as seeing the session.

6. **Walkthrough, and five card answers by Ryan**
   - Blocked by: 4.
   - Delivers: one browser walkthrough of the key flows (focus and Esc order); the outside check: Ryan does his next five card answers with peek and `n` only and says where it got in his way. Evidence in the ticket's folder, and a follow-up ticket for each problem found. Done by the coordinator with Ryan.

## Order

1 can start now. Then 2, 3, 4 one after the other (each builds on the panel machine of the one before). 6 after 4. 5 after 4 and after `fm-2a4.4`.

## Note

Tickets 1 and `fm-eww.2` (save the last screen while a session runs) both touch the code that saves a session's screen. They do not block each other; the second one to build merges onto the first.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
