## Summary

Second ticket of the epic "sessions navigation": the peek panel.

```mermaid
stateDiagram-v2
  [*] --> page_only
  page_only --> peek_open: Peek on a session
  peek_open --> peek_open: Peek on another session (replaces it)
  peek_open --> page_only: Esc, Close, click outside, Back, or going to another page
```

- One panel that every page can open: `ForemanWeb.Panels.button` or a `foreman:panels` event. A `PeekLive` child in the layout owns the reader for that one session, through the shared pane reader.
- Header: badge, name, kind and coordinator, then Open page, Focus terminal and a close icon. Body: live output (one read per second while open and visible), or the saved screen and the end reason for an ended session.
- Opens from an eye button on tree rows, pinned rows, grid cards and "Waiting on you" rows, and from the "Asked by" name on a card. On Sessions and Needs you the address keeps `peek=<id>`.
- The panel machine is a `Foreman.Fsm` table sent to the browser as data. No JavaScript package or test runner is added.

## Evidence

- **Before:** to see what a session does, Ryan opens its page and loses his place, or goes to the terminal.
  **After:** in the browser check, output shows 115 ms after a peek opens from a card, and text typed in the card's box is still there after Esc. A pane is read only while the peek is open and the tab is visible.
- 180 focused tests pass on the pushed commit (main merged in). Screenshots at 1440, 820 and 390, light and dark, for live, ended, error, loading and not found.
- Ryan answered the try-it card "Works" on 2026-12-03, on this commit.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Behaviour change: on a card, a click on the "Asked by" name opens the peek and no longer goes to the session page ("Open page" in the peek does). Every routed page's layout gains the panel hooks.
