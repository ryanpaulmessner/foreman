## Summary

Second ticket of the epic "one safe way to type into a pane". Every board path that types a line into an agent's pane now calls one function.

```text
PaneTyper.type(socket, pane, harness, text)
  take the lock for this pane
  caller's own identity checks
  read the prompt box            not empty or not readable -> refused (no key)
  idle check (message callers)   not idle                  -> refused (no key)
  type the text                  Claude: 20 characters at a time, 80 ms apart; Pi: one batch
  read the box again             not exactly our text      -> not entered (no Enter)
  idle check again               not idle                  -> not entered (no Enter)
  Enter                                                    -> entered
```

It never deletes text and never retries. Callers: queued notes, Send message, card Ask, notes to coordinators, the close-out nag, the three Continue paths and the model-pin lines. The Reply box and the option keys keep their own checks and take the pane lock only. A test lists the allowed `send-keys` call sites.

## Evidence

- **Before:** about eight paths typed with their own checks or none; a message could land in a half-written draft.
  **After:** on a real scratch Claude Code and a real scratch Pi: a short text and a 1900-byte text each end "entered" with one Enter; text added before Enter gives no Enter; a draft in the box gives no key and the draft is unchanged (`builds/fm-jsa.2/report.md`, "Real-client proof").
- 117 touched tests pass. Full suite: the same 27 failures as the base. Mutations that remove the lock or the compare fail tests.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Deploy dependency: slow typing makes the old activity rule mark a session as working, and the idle check then holds back Enter. Run this on the board only together with the screen-based session status (the monitor ticket of the session status epic). Merging to GitHub alone changes nothing on the running board.
