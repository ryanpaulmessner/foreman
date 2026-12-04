## Summary

Fifth ticket of the epic "one safe way to type into a pane": Send message on the session page waits in the queue and sends when the session is free.

```mermaid
stateDiagram-v2
  [*] --> empty
  empty --> waiting: Send
  waiting --> empty: Cancel (the text goes back in the box)
  waiting --> sent: the queue typed it and the agent started
  waiting --> result: sent but not started, not entered, or session ended
  sent --> empty: 10 s pass
  result --> waiting: Send
```

- **Send is on for every live session.** It was off while the agent worked or showed a dialog. Send is off only when the pane is closed or tmux does not answer.
- **The page types nothing.** Send stores one message in the same queue that card questions use. The queue types it when the session is idle with an empty text box. There is no second way to type.
- **One waiting message per session.** A second Send is refused with "Could not send to <name>: a message already waits. Nothing changed."
- **The line under the box** shows the stored state: "Waiting to send: <name> is working." with Cancel, then "Sent just now." for 10 s, or one of the result lines with Focus terminal or a copy field. The result lines are the card's own component and say "message" in place of "question".
- A session that ends closes its waiting message as "session ended".
- New page machine for the box (`empty`, `waiting`, `sent`, `result`), with its generated doc. The session lifecycle machine now queues a message where it sent one.
- No migration.

## Evidence

- **Before:** a working session showed no box: "Send message (The agent is working. A message now interrupts it.)". **After:** the box is on, and the message waits.
- A real Claude Code 2.1.336 in a scratch tmux server got two messages from the page through the real queue. Each was typed once, and Claude replied.
- One LiveView test for each state; queue tests for typed once, a draft holds it, a permission dialog gets no key, Cancel, one at a time, session ended.
- The web, queue and session tests pass on the final tree in my own run.
- Pages checked at 1440, 820 and 390, light and dark, before and after.
- Ryan answered the try-it card "Works" on 2026-12-04.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This code decides when the board types into an agent's pane. It adds no typing path: the queue and its guards are the ones already merged. The part to watch: a message to an idle session can wait up to one monitor tick (3 s) before the queue types it. The same waiting copy shows when the session is at a permission dialog.
