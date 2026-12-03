## Summary

Third ticket of the epic "one safe way to type into a pane": the board's one message queue.

```mermaid
stateDiagram-v2
  [*] --> waiting
  waiting --> typing: the prompt is empty and the agent is idle
  typing --> waiting: the box is not empty at the last check (no key typed)
  typing --> entered: the box holds exactly our text, Enter
  typing --> not_entered: other text in the box, or not readable
  typing --> failed_while_typing: tmux error
  entered --> sent_started: the agent starts within 10 s
  entered --> sent_not_started: 10 s pass
  waiting --> expired: the hold time ends
  waiting --> cancelled: cancel, or the card is answered
  waiting --> session_ended: the session ends
```

- `QueuedNotes.enqueue(target, sender, kind, text, hold)` for six kinds; hold defaults: 10 min for a note to all, 60 s for a CLI send, no limit for the others.
- A message is typed at most one time, only through the typing function. Only a refusal before any key returns it to waiting.
- The typing function's read-back now polls every 100 ms for up to 2 s and presses Enter at the first equal read (a single read after 150 ms gave up too early on a real Claude).
- Fix found on the way: a long prompt pushed the prompt box's top border out of the status reader's region, and the session read as working.
- Migration: maps the five old states to the new ones, adds sender and hold columns, and makes the card index non-unique. Reversible.

## Evidence

- **Before:** only answer notes and relaunch notes could wait; every other message was typed at once or refused.
  **After, on a real scratch Claude:** a message waited while Claude worked and ended "sent, started"; a hold of 1 s expired with nothing typed; a draft in the box kept the message waiting and the draft unchanged; five 1900-byte messages in a row all ended "sent, started" with one Enter each (`builds/fm-jsa.3/report.md`).
- 330 focused tests pass. Full suite: the same 27 failures as the base.
- Ryan answered the try-it card "Works" on 2026-12-03 (the note line's wording per state).

## Merge Danger

**Door:** two-way (the down migration needs no duplicate card ids)

**Blast Radius:** board

Run the migration with the old worker stopped. This decides when the board types into agent panes; it relies on the screen-based session status that is already on main.
