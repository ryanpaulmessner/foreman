---
id: fm-2a4.4
title: "Show \"Done\" for sessions that finished and are not yet seen"
type: task
status: closed
priority: 2
parent: fm-2a4
blocked_by: ["fm-2a4.3"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged in PR 62 (17c9008); try-it answered Works"
---

Spec: `docs/specs/sessions-polish.md`. Design pack: `docs/specs/sessions-polish.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb (the row actions go at the right end of the row beside Focus terminal, not under the badge; see the pack's open findings).

## What to build

The finish time: set when a session goes from working to idle. If Ryan looks at the session at that moment (the seen decision of the ticket before this one), the seen time is set too. The first idle after a resume is not a finish; the first idle after a launch with a task is. A session that goes from waiting on a question to idle with no work in between keeps the finish time it had.

"Done" = idle, and the finish time is later than the seen time. Which label shows: Waiting on you, then In review, then Done, then Working, then Idle. The tree's order does not change; the grid sorts Done after Waiting.

Where it shows: a "Done" badge with "finished <time> ago" on the tree row, the grid card and the session page (through the shared status component). The strip becomes "Waiting on you <n>" and "Done <m>". Row actions "Mark as seen" and "Mark as not seen" ("Mark as not seen" on an idle session that never finished sets its finish time to the time it became idle). A folded coordinator row shows "<n> waiting · <m> done" for its builds, and opens by itself when one of its builds starts to wait on Ryan. Counts count the label that shows. Covers decisions 1 and 3.

## Data (from the design pack)

```mermaid
erDiagram
  agent_sessions {
    timestamp finished_at "+ last time it went from working to idle"
    timestamp seen_at "from the ticket before this one"
  }
```

## State (from the design pack)

```mermaid
stateDiagram-v2
  w: Working
  i: Idle
  d: Done (not seen)
  q: Waiting on you
  [*] --> w
  w --> d: the agent ends its turn, you do not look
  w --> i: the agent ends its turn, you look (or first idle after a resume)
  d --> i: you look at it
  i --> d: you mark it as not seen
  d --> w: the agent starts a turn
  i --> w: the agent starts a turn
  w --> q: the agent asks you
  q --> w: you answer
```

No lifecycle state is added: "Done" is the idle state plus the two times. Rules to keep (model check: https://claude.ai/artifact/GktsSnB2uTh5SMBkexi4Na): only an idle session shows Done; a session you look at never shows Done; the first idle after a resume is not Done.

## Acceptance

- [ ] With a fake tmux runner: a turn that ends with the pane not in front shows "Done" within 10 s and counts in "Done <m>"; the same turn with the pane in front of a focused client shows Idle.
- [ ] Seeing a Done session (terminal, output tab, or "Mark as seen") clears the mark; "Mark as not seen" puts it back.
- [ ] A resumed session's first idle is not Done; a session launched with a task is Done after that task.
- [ ] Waiting on a question to idle with no work in between: no new finish.
- [ ] A build In review shows In review and is not counted in "Done <m>".
- [ ] A folded coordinator shows "1 waiting · 2 done" for its builds, and opens by itself when a build starts to wait on Ryan, also when the browser remembered it folded.
- [ ] The badge, the strip and the row actions work in the Grid view; the grid sorts Done after Waiting.
- [ ] Old sessions (no finish time) show no Done after the migration.
- [ ] `verify ui` of the Sessions page (Tree and Grid) and the session page at 1440 and 820, light and dark, before and after.
