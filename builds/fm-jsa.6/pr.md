## Summary

Sixth ticket of the epic "one safe way to type into a pane": a note to all coordinators waits up to 10 minutes and lists its results.

- **One queued message for each target.** The note no longer types into panes at once and skips the busy ones. Each coordinator and registered session gets one message in the board's queue with a 10 minute hold. The queue types it when that session is idle with an empty text box. After 10 minutes the message ends, and nothing is typed later.
- **The Sessions page lists a result for each target** after Send, with the board's state dot:

  | Row text | Means |
  |---|---|
  | Sent | The note was typed |
  | Waiting to send (working) | The note can still arrive |
  | Not sent: still busy after 10 min | The hold ended; nothing was typed |
  | Not sent: ended | The session ended |

  The list changes live, stays after a reload (its ids are in the address), and has a close button. The note box is empty again after a Send, so a second click does not send the note again.
- **`foreman note --all-coordinators`** prints the same list as JSON. `delivered` and `skipped` keep their keys and shapes; `targets` (each with `name` and `state`) and `waiting` are new. A busy target is now in `waiting`, not in `skipped`: the note can still arrive, so the caller must not send it again.
- The sender is not a target of its own note. No migration and no machine change.

## Evidence

- **Before:** "Sent to 1 coordinator." and "Not sent to coord-busy, coord-late: the agent is busy."; the busy ones never got the note. **After:** on a scratch board, the idle coordinator got the note at once; the busy one got it one time after it became idle; the one that stayed busy ended as "Not sent: still busy after 10 min" with nothing typed.
- Queue tests with a fake clock: typed one time at 599 s, ended at 600 s, nothing typed after that; an ended target; a monitor tick during Send does not type the note twice.
- A test proves this and the agent send command do not disturb each other's messages.
- 129 note, send, queue and Sessions page tests pass on the final tree in my own run. Full suite: the same 27 failures as main.
- Pages checked at 1440, 820 and 390, light and dark, before and after.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This changes when the board types a note into each coordinator's pane. All typing still goes through the queue and its guards. The part to watch: agents that read the CLI output must read `targets` or `waiting`; the skill text for that changes in the skills repo after this merge. The scratch target in the proof was a stand-in agent, not a real one.
