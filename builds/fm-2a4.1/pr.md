## Summary

First ticket of the epic "sessions attention": pin a session so it stays on top of the Sessions page.

```text
agent_sessions
  + pinned_at     null = not pinned; the pin order

Sessions page (Tree and Grid)
  Pinned <n>      above the "Waiting on you" strip, in pin order, same columns as the tree;
                  a build shows "from <coordinator>"
  row actions     pin button beside Focus terminal: outline on hover or focus,
                  filled and always visible when pinned
  a pin ends      on Unpin, or 7 days after the session ended
```

## Evidence

- **Before:** no way to keep chosen sessions on top.
  **After:** 48 touched tests pass; pins stay over a reload and a board restart; row heights are the same on hover (measured in the browser at 1440 and 820).
- Screenshots at 1440 and 820, light and dark, Tree and Grid, with and without pins and with an ended pin. One polish round after the coordinator's look: pinned rows use the tree's columns and show the filled mark at rest.
- Ryan answered the try-it card "Works" on 2026-12-03.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One nullable column on `agent_sessions`, no backfill. Run the migration before the new code serves.
