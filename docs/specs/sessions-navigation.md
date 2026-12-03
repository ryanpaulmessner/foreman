# Sessions navigation: peek, keys and a go-to picker

Status: approved by Ryan on 2026-12-03 (card ed69a873). Draft epic: `draft:sessions-navigation` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, group D. Spec 4b of the herdr comparison, the last one.

## Goal

Ryan can look at any session's live output without leaving the page he is on, move through sessions and cards with the keyboard, and jump to a session by typing part of its name.

## Why

To see what a session is doing, Ryan opens its page (and loses his place in Needs you or the tree) or goes to the terminal. With about 20 sessions he does this many times an hour. The board has no keyboard keys at all, so every move is a mouse move, and finding one session means reading the tree.

Ryan chose "Keys and picker" on card c394e5a8: peek, list keys, a jump key and a go-to picker. No full command palette: the board has few pages and few actions, and each action has a button.

Success for Ryan: from a card in Needs you he sees what the asking session shows, answers, and is still on the card; and he reaches any session in two or three keystrokes.

## Non-goals

- A command palette that lists actions.
- Changing the keys, or key chords with Ctrl, Alt or Cmd (one exception: Cmd+K or Ctrl+K also opens the picker).
- Typing into a session from the peek panel or the picker (Send message stays on the session page).
- Making session names inside terminal output into links.
- More than one peek at a time, or a peek that stays open as a second column.
- Phone width.
- Anti-goal: a key that does something while Ryan types in a text box.

## Decisions

1. **Peek (agent call).** A panel on the right side of the page shows one session: a header line and its output. It opens over the page; the page under it stays as it was.
   - Header: the state badge and status line (the shared component), the session's name and kind, "from <coordinator>" for a build, then "Open page", "Focus terminal" and Close.
   - Body, live session: the last 200 lines of the pane, read one time per second while the panel is open and the browser tab is visible. It uses the same pane reader machine as the session page's output tab, with the same colours and links. Today the reader's timer, capture and save steps are private to the session page; they move to one shared place that both use, and the output tab behaves as before. Like the output tab, an open peek also saves the session's last screen.
   - The peek is one panel that every page can open. It has its own process on the board, so a page does not need to know about it.
   - Body, ended session: the saved last screen with its "Screen from <time> ago" line, or "No output was saved for this session."
   - Where it opens from: a Peek button on each tree row and grid card (beside Focus terminal), also for an ended row; the session name in a card's "Asked by" line (today that name is a link to the session page; "Open page" in the peek takes that role); a Peek button on each row of the "Waiting on you" strip (the row's own click still opens its card); and the picker. A card whose source is unknown has no peek. A session's own page has no Peek button for that session, so one pane is never read two times for one browser.
   - "Focus terminal" in the header has the same on and off states as on the session page.
   - It closes with Esc, the Close button, or a click outside it. Opening a second peek replaces the first.
   - On the Sessions page and on Needs you the address bar gets `peek=<session id>` beside the page's own values (for example the open card), so a reload keeps the peek and the Back button closes it. On other pages the peek opens without a change to the address.
   - Going to another page (a `g` key, a picker row, a link) closes the peek.
   - Looking at a peek counts as seeing the session (the rule of the Sessions attention spec: output on screen in a focused tab for 2 s). This part is built after that spec's "Done" ticket.
   - At 820 the panel takes the full width of the content area.

2. **Keys (user: "Keys and picker", card c394e5a8; the key choices are agent calls).** Keys act only when no text box, select or editable area has focus and no Ctrl, Alt or Cmd key is down.

   | Key | Where | Does |
   |---|---|---|
   | `j` / `k` | Sessions (tree and grid), Needs you | Moves the highlight down / up in the order on screen |
   | `Enter` | A highlighted row | Opens it: the session page, or the card |
   | `Space` | A highlighted session row | Opens its peek |
   | `n` | All pages | Goes to the next thing that needs Ryan: the next pending card in Needs you's own order, starting after the card that is open (opens it in Needs you); after the last card, the sessions that are Done, one by one (on the Sessions page, with the peek open); then the first card again. |
   | `g` then `n` `s` `a` `i` `w` `p` | All pages | Goes to Needs you, Sessions, Answers, Initiatives, This week, Pull requests |
   | `/` | All pages | Opens the picker (also Cmd+K or Ctrl+K) |
   | `?` | All pages | Shows the list of keys |
   | `Esc` | All pages | Closes the peek, the picker or the key list, the innermost first |

   The highlight is a visible outline on one row. It starts on the first row when `j` is pressed. The list of keys in `?` comes from the same table the key handler uses, so the two cannot differ. "The order on screen" is what is drawn: folded rows and hidden groups are skipped. "Done" is the state from the Sessions attention spec; until that is built, `n` uses cards only and the picker has no Done group and no `d` filter. Settings and Previews have no `g` key; the picker reaches them.

   Esc and what is open today: the board already has panels that close on Esc (the request drawer and the ticket sheets, which are the component library's own sheets, and the document panel on Needs you, which listens for every Esc on the page). All of them and the three new panels follow one rule: one Esc closes one thing, the one on top. The library's sheets keep their own handling and go first when one is open. The Needs you document panel changes to take part in the same order. Esc is the one key that also works from inside a text box.

3. **Go-to picker (user: "Keys and picker"; the details are agent calls).** An overlay in the middle of the page with one text box and a list.
   - The list holds, in this order: live sessions (Waiting on you, then Done, then Working, then Idle), pending cards, then the pages. Each session row shows its state badge, name, kind, ticket and coordinator. Each card row shows its question and the session that asked.
   - Typing filters the list: the text is matched against a session's name, ticket, branch and coordinator, a card's question, and a page's name. The matched letters are marked.
   - A status filter: with the box empty, `w`, `d`, `k` or `i` followed by Space sets the filter to Waiting, Done, Working or Idle and shows it as a chip in the box; Backspace on an empty box removes the chip. The chips can also be clicked.
   - Up, Down, Ctrl+N and Ctrl+P move; Enter opens the session page, the card or the page; Shift+Enter (or the row's Peek button) opens a session's peek; Esc closes.
   - The list is read when the picker opens and is kept current while it is open.

4. **State table for the panels (agent call).**

   | State | Event | Next |
   |---|---|---|
   | nothing open | Peek on a session | peek open |
   | nothing open | `/` | picker open |
   | nothing open | `?` | key list open |
   | peek open | Peek on another session | peek open (the new session) |
   | peek open | Esc, Close, click outside, Back | nothing open |
   | peek open | `/` | picker open over the peek |
   | picker open | Enter on a row | nothing open (and the browser goes there) |
   | picker open | Shift+Enter on a session | peek open (that session), picker closed |
   | picker open | Esc | what was open before it (the peek, or nothing) |
   | key list open | Esc or `?` | what was open before it |

   Rules, in Ryan's words:
   - A key never does anything while I type in a box.
   - Esc always closes the thing on top, and nothing else.
   - One peek at a time.
   - The board reads a pane for a peek only while that peek is open and my browser tab is visible.
   - Closing a panel leaves the page under it as it was, with the highlight where it was.

## UI states

Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA

**Peek panel**

| State | Copy |
|---|---|
| Loading | "Reading the terminal…" with the output skeleton (today's loading state of the output tab) |
| Live | Header + output |
| Live, tmux error | Today's line from the output tab, with the last output under it marked as old |
| Ended, with a saved screen | "Ended <time> ago…" (the ended header of the session page) + the saved screen |
| Ended, no saved screen | "No output was saved for this session." |
| Session not found (a stale `?peek=` link) | "This session is not on the board." with Close |

**Picker**

| State | Copy |
|---|---|
| Empty box | Placeholder: "Go to a session, a card or a page". The full list. |
| Results | The filtered list, matched letters marked |
| No results | "Nothing matches "<text>"." and, when a status chip is set, "Remove the <status> filter" as a button |
| No live sessions and no cards | The pages only |

**Key list (`?`)**: a title "Keys", the table of decision 2 in two columns, and "Esc closes this".

## Acceptance checks

- [ ] From an open card in Needs you, click the session name in "Asked by": the peek opens with live output within 2 s; Esc closes it; the card is still open with its text box content kept.
- [ ] The peek's output changes while the pane changes, and the board stops reading that pane within 2 s after the peek closes or the browser tab is hidden (count the tmux captures).
- [ ] A reload with `?peek=<id>` shows the same peek; Back closes it.
- [ ] A peek of an ended session shows its saved screen.
- [ ] `j` and `k` move a visible highlight through the Sessions tree in the order drawn and skip folded rows; Enter opens the session page; Space opens the peek.
- [ ] With the cursor in the card's text box, in Send message, or in the picker's box, pressing `j`, `n`, `g`, `?` types the letter and does nothing else.
- [ ] `n` with two pending cards opens the first, then the second; with no cards and one Done session it opens that session's peek.
- [ ] `/` opens the picker; typing three letters of a session name leaves that session on top; Enter opens its page; Shift+Enter opens its peek.
- [ ] In the picker, `w` then Space shows only sessions that wait on Ryan, with a chip; Backspace removes it.
- [ ] `?` lists every key in decision 2, and a test fails when a key is added to the handler and not to the list.
- [ ] Esc with the picker open over a peek closes the picker only; a second Esc closes the peek.
- [ ] All three panels can be used with the keyboard alone, keep focus inside while open, and give it back to where it was when they close.
- [ ] The model check of the panel table holds its rules (report: https://claude.ai/artifact/3PKxKT8mCmqj55ffPvYwUt).
- [ ] On Needs you with the document panel open and a peek over it, one Esc closes the peek and the document panel stays; a second Esc closes the document panel.
- [ ] With the request drawer open, Esc closes the drawer only.
- [ ] On a session's own page there is no Peek button for that session, and opening a peek of another session there starts one reader for that other pane only.
- [ ] The session page's output tab works as before (its existing tests pass unchanged).
- [ ] From outside the code: Ryan does his next five card answers using peek and `n` only, without the terminal for a look, and says where it got in his way.

## Verification plan

- Seam 1 (existing): the pane reader with a fake tmux runner, for "read only while a peek is open and visible".
- Seam 2 (existing pattern): the keys and the panel states are one declared table on the board side (a `Foreman.Fsm` machine and a key table), sent to the browser as data, as the notification-permission machine is today. The foreman repo has no JavaScript package setup and no JavaScript test runner, and this spec adds none. The table and the machine are tested in Elixir; the small browser script that applies them is proved by the walkthrough.
- Seam 3 (existing): LiveView tests for the peek states, the picker list and filter, and the `?peek=` address.
- Seam 4: one browser walkthrough (the house `walkthrough` tool) for the key flows, because focus and Esc order cannot be proved in a LiveView test.
- UI evidence: `verify ui` of the peek (live, ended), the picker (empty, results, no results, chip) and the key list at 1440 and 820, light and dark.
- Outside check: the five card answers above.

## Ask-first boundaries

- Any key that acts while a text box has focus, or any key chord beyond Cmd+K / Ctrl+K.
- Sending text or keys to a pane from the peek or the picker.
- A pane read faster than one time per second, or for a peek that is not open.
- Adding a JavaScript package setup, a JavaScript library or a JavaScript test runner to the foreman repo.
- A change to how the session page's output tab behaves (moving its reader steps to a shared place is allowed; a visible change is not).

## Left to the builder

- The fuzzy match rule and its ranking.
- The panel's width at 1440.
- Where the key handler lives in the page script, and how the highlight is drawn, following the mockup.
- The order of the pages in the picker.
