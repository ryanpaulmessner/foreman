## Summary

The outside check of the epic "safe send", done on a real Claude session and a real Pi build, and one bug fix it found.

- **The check passes.** With half a sentence typed in an agent's prompt, Ask on a card showed "Waiting to send", typed nothing, and the question arrived one time, after the hand-typed turn. `foreman send` to a working build arrived one time, after the build stopped.
- **Bug fixed:** a short Claude turn that only the hooks saw (about 1 s, between two queue ticks) was recorded as "sent, not started", so the card said "Sent. coordinator did not start to work on it." although Claude had answered. The hook path now tells the queue that the session started to work, as the screen path already did.

## Evidence

- Half sentence: 5 runs on a real Claude, 2 on a real Pi; `foreman send`: 2 runs. Each has a headless video and a pane capture each second, on a scratch tmux server and a scratch board.
- The bug: seen in the second Claude run; a new test fails before the fix and passes after it; the next 3 Claude runs ended "sent, started".
- Queue, hook and status tests pass in my own run on the tree merged with main (140 tests). Full suite: no new failures against the base.
- No page file changes.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One call added in the hook path, inside the transaction that already holds the session row; the same call and lock order as the screen path.
