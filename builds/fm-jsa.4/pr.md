## Summary

Fourth ticket of the epic "one safe way to type into a pane": Ask on a card goes through the message queue.

- Ask stores the question as a waiting queue message. The board types it only when the asking session is free (empty prompt, idle). It no longer types into a busy session.
- The card shows the state of the question: "Waiting to send: <session> is working." with Cancel, then the question in the thread when it is sent, or a line for "sent, did not start", "not sent" and "session ended".
- Cancel puts the text back in the box. A card that is answered first closes the waiting question as "Not sent: the card was answered first."
- Hook cards and report cards keep Ask. Only a rule-made card has no Ask, as before.
- Migration: keeps the text of a card question on its queue row. Reversible.

## Evidence

- **Before:** Ask typed into the session at once, also while it worked, or was refused.
  **After, on a real scratch Claude:** a question asked on a card reached the session through the queue, ended "sent, started", and Claude answered it (`builds/fm-jsa.4/report.md`).
- Needs you and card question tests pass (29 tests in my own run; 214 focused tests in the builder's run). Full suite: the same 27 failures as main.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Run the migration before the new code serves cards. This relies on the message queue and the screen-based session status that are already on main.
