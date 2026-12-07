## Summary

Sixth ticket of the epic "sessions attention": a notification when a coordinator finishes its turn.

```mermaid
stateDiagram-v2
  [*] --> pending: a session becomes Done
  pending --> sent: still Done after 5 s
  pending --> skipped: seen, snoozed, a build with a live coordinator, or switched off
  skipped --> pending: a snoozed session wakes and is Done
  sent --> [*]
```

- **What you get:** one notification, title "<session> finished", body "<project> · <ticket or kind>", 5 s after a session becomes Done and is still Done.
- **Who sends one:** every coordinator. A build sends one only when its coordinator is not live, because a live coordinator reads the build's result itself.
- **Channels:** the same two as card notifications. The macOS notification has no click action. A click on the browser notification opens the session page.
- **One for each finish:** the key is the session and its finish time, stored in a new table, so a reload or a board restart sends none again.
- **Snooze:** a snoozed session sends none. If it is Done when it wakes, it is sent then.
- **Off switch:** `board.finish_notifications = false`. `board.os_notifications = false` also stops the macOS one.
- A finish that is more than 2 minutes old when the board first sees it sends none (for example after the board was down).
- Card notifications do not change.

New table `session_finish_notifications` (reversible migration, safe while the old code serves pages).

## Evidence

- **Before:** a coordinator that finished gave no signal outside the page. **After:** in the preview, each finish gave one macOS sender call (logged, not shown) and one browser notification 5.0 s later; a build with a live coordinator gave none. The real macOS banner was not shown in any check.
- Tests with a fake sender and a fake clock for each rule: one for each channel after 5 s, none when seen inside the 5 s, the build rule, the snooze rule, none again after a reload or a restart, the off switch, and the click target.
- Headless browser check with the Notification API recorded: one browser notification with the right title and body, the click opens the session page, a reload gives none, a card notification still arrives.
- Full suite: the same known failures as the base.
- Ryan answered the try-it card "Works" on 2026-12-07.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This interrupts Ryan, so the failure to watch is a wrong or repeated notification. The stored key and the second read after 5 s cover that. It adds no second write to the session row in the status tick.
