## Summary

A ticket of the epic "session status you can trust": a card for a prompt the board sees on a Claude session's screen. Ryan chose "Make a card".

```text
monitor tick, a Claude pane on the default tmux server
  a prompt rule matches (permission dialog, question with options)
    the session has no open card   -> open one session-waiting card
                                      facts: source rule, rule id, pane, pid, the dialog's lines (max 15)
    it has a card (hook, report, rule, or any other) -> no second card
  the rule has not matched for two reads -> close the rule card (and end its snooze, with no notification)

the card: "<session> waits at a permission dialog" + the dialog text in terminal style
          + "Answer it in the terminal. The board does not type this answer."
          actions: Focus terminal, Snooze, Withdraw (no note box, no Ask)
```

No card for a session on the board's own tmux server (its hook card is the only one), and none for a session with no project and ticket; that session still shows Waiting on you. No migration: the facts fit the existing column. The lifecycle and request machines do not change. Lock order stays project lock, session-name lock, session row.

## Evidence

- **Before:** a Claude started by hand stops at a dialog and nothing tells Ryan.
  **After, on a real Claude Code in a scratch tmux server:** one card 1.9 s after a Bash permission dialog; closed 6.1 s after the answer in the terminal (`builds/fm-w7e.3/report.md`).
- 234 focused tests pass on the pushed commit (main merged in), including the meeting with card snooze. Screenshots at 1440, 820 and 390, light and dark.
- Ryan answered the try-it card "Works" on 2026-12-03, on this commit.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

The card shows up to 15 lines of pane text (the dialog only). The rules were checked on Claude Code 2.1.335.
