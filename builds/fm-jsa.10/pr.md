## Summary

A copy fix in the epic "safe send". When a message waited because an idle session had half-typed text in its prompt, the card said the session "is working".

- **New line:** "Waiting to send: <session> has text in its prompt." on the card and on the session page, when the session is idle and the queue found text in its prompt. Ryan chose this line on a card.
- **Unchanged:** "Waiting to send: <session> is working." in every other case, also for rows from before this change.
- **How:** the queue check saves the time it found the text, one time for each idle spell, on the message row through the declared machine (new event `prompt_text`, waiting to waiting). The line follows at once when the session starts to work.
- **Migration:** one nullable column on `queued_notes`, no default, reversible. The old code keeps serving while it runs.

## Evidence

- New queue tests (8) and one LiveView test each for the card and the session page, failing before the change.
- A draft that stays is saved one time over many checks, and the session row is not written (test, and 10 minutes on the preview).
- `verify ui` of both lines on the card and the session page at 1440, 820 and 390, light and dark: clean.
- Queue and LiveView tests pass in my own run on the tree merged with main (557 tests). Full suite: no new failures against the base.
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One write per idle spell on the message row only. An idle session whose prompt cannot be read now shows the draft line where it showed the working line; nothing is typed in either case.
