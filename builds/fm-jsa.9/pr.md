## Summary

A bug fix in the epic "one safe way to type into a pane": the prompt reader could not read a fresh Claude Code 2.1.336 screen, so the board's queue held every message for such a session.

Two causes, both fixed in the reader only:

- **A link in the startup notice.** The screen holds an OSC 8 link. The decoder now removes OSC 8 links that end with `ESC \` and keeps the link text. Each other escape still makes the screen unreadable.
- **A cursor drawn on the suggestion.** Claude can draw its cursor as a reverse-video first letter of the dim suggestion. The reader now reads that box as empty, but only when the first letter is reverse and each other letter is dim.

What stays the same: a reverse letter followed by normal text is typed text. Text that is part dim and part normal is still refused. The code that types, the queue and the times when the board types are not changed.

## Evidence

- **Before:** on a real scratch Claude with the suggestion "write the todo app" and a reverse `w`, the reader gave `cannot_read`, and the queued message stayed waiting. **After:** the reader gave an empty box, the queue typed the message one time, and Claude answered the message, not the suggestion.
- **Ryan's own text is safe:** with a typed draft and the cursor on its first letter, the reader gave the draft's text, the message stayed waiting, and the pane was the same byte for byte before and after.
- 21 new real captures as fixtures: the cursor on a suggestion (startup and after a reply), typed text with the cursor at the start, middle and end, one typed letter of a suggestion, and an empty box.
- Each fixture that was there before reads the same on the old and the new code (80 results).
- 64 reader, typer and delivery tests pass in my own run. Full suite: the same 27 failures as main.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This decides when the board may type into an agent's pane. The one new "empty" result is a box where each letter is dim but a reverse first letter. A wrong "empty" still meets the typer's second guard: it reads the box back after it types, and it does not press Enter when the text differs.
