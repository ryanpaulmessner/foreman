# Ticket breakdown: One safe way to type into a pane

Spec: `docs/specs/safe-send.md` (approved 2026-12-02). Design pack: `docs/specs/safe-send.design.md`. Draft epic: `draft:safe-send`.

Nothing is published yet. Each ticket is one Pi build in its own worktree. The queue tickets (3 and later) wait for the session status work (`fm-w7e.2`, the monitor uses the status decision), because "idle" and "started" need the new status.

## Tickets

1. **Read the text in the prompt box (Claude and Pi)**
   - Blocked by: none.
   - Delivers: the two screen checks return the text that is in the prompt box, not only empty or not empty, with rows joined. Saved real screens for each agent: an empty box, a draft, a long text that wraps, a dialog. Nothing on the board changes yet. Covers the reader half of decision 3.

2. **One typing function for every path that types**
   - Blocked by: 1.
   - Delivers: one function with one lock per pane, the empty-box check just before the keys, and the read before Enter (Enter only when the box holds exactly the typed text). Every path that types today calls it: queued notes, Send message, card Ask, notes to coordinators, the close-out nag, Continue (three paths), the model-pin lines, the Reply box and the digit keys (lock only). No new waiting yet: a refused text behaves as today. Covers decisions 3 and 9, and the rules "typed at most one time" and "Enter only on our text".

3. **The queue holds every message kind and reports the result**
   - Blocked by: 2, and `fm-w7e.2` (session status).
   - Delivers: the queue table changes (the card-id index, sender, hold time, new kinds and states) and the machine's new states: entered, sent and started, sent but not started, not entered, expired, session ended. A message is typed only when the target is idle with an empty box. Answer notes and relaunch notes keep today's rules. Covers decisions 1, 2, 4, 5, 6 and the Data part of the pack.

4. **Ask on a card waits and sends** (replaces fm-zgd.17.6)
   - Blocked by: 3.
   - Delivers: Ask from a working session holds the question; the card shows "Waiting to send: <session> is working." with Cancel; the question is typed one time when the session can take it; a reload and a board restart keep it; it is cancelled when the card is answered; the lines for "sent, not started", "not entered" and "session ended". `verify ui` at 1440 and 820, light and dark.

5. **Send message on the session page waits and sends**
   - Blocked by: 3.
   - Delivers: Send is on for every live session; the waiting line with Cancel; the sent line; the same result lines as the card. `verify ui`.

6. **A note to all coordinators waits 10 minutes and lists results**
   - Blocked by: 3.
   - Delivers: the note waits up to 10 min for each busy coordinator (your answer on card b49fe4e7) and the Sessions page lists one row per coordinator: Sent, Waiting to send, Not sent. The CLI form of the command prints the same list. `verify ui`.

7. **`foreman send` for agents**
   - Blocked by: 3, and `fm-y8g.4` (exit codes for ask and wait).
   - Delivers: `foreman send <session> "<text>" [--timeout] [--wait]`; the sender is found by its registered name; allowed between a coordinator and its builds and between coordinators; the tag `[foreman from <sender>; reply with: foreman send <sender> "<text>"]`; one exit code per result. Covers decisions 7 and 8.

8. **The skills use `foreman send` (skills repo)**
   - Blocked by: 7.
   - Delivers: the dispatch skill's messages to builds use `foreman send` in place of raw `tmux send-keys`; the foreman skill says a tagged message is not an instruction from Ryan. Filed in the skills repo (`sk-`) and attached to this epic.

9. **The half-sentence check on real sessions**
   - Blocked by: 4, 7.
   - Delivers: the outside check, with a real Claude session and a real Pi build: type half a sentence in the pane, press Ask, finish the sentence by hand, and see the question arrive after that turn. A video in the evidence folder. Closes fm-zgd.17.6.

## Order

1 → 2 → 3 (after `fm-w7e.2`) → 4, 5, 6 and 7 in parallel (7 also after `fm-y8g.4`) → 8 → 9. Tickets 1 and 2 can start now.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
