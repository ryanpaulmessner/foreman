---
id: fm-df9.1
title: "One shared pane reader for the session page's output tab and the peek"
type: task
status: closed
priority: 2
parent: fm-df9
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-04
close_reason: "Merged as PR 52; try-it and merge cards answered"
---

Spec: `docs/specs/sessions-navigation.md`. Design pack: `docs/specs/sessions-navigation.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## What to build

Today the pane reader machine (`Foreman.PaneReader`) is declared in one place, but its timer, its tmux capture and its save of the last screen are private to the session page. Move those steps to one shared place that a second user (the peek panel, next ticket) can use with its own "the output is shown" fact. The session page's output tab uses the shared steps and behaves as before. Nothing new shows on a page. Covers the reader part of decision 1.

Note: ticket `fm-eww.2` (save the last screen while a session runs) touches the same save step. Neither blocks the other; if it is merged first, build on it.

## State (from the design pack; the machine does not change)

```mermaid
stateDiagram-v2
  [*] --> off
  off --> polling: the pane is live and the output is shown and the tab is visible
  polling --> paused: the output is hidden or the tab is hidden
  paused --> polling: shown again
  polling --> tmux_error: tmux does not answer
  tmux_error --> retrying: retry
  retrying --> polling: tmux answers
  polling --> off: the pane is gone
```

## Acceptance

- [ ] The session page's existing output tab tests pass unchanged.
- [ ] With a fake tmux runner, a second user of the shared steps reads a pane one time per second only while its "shown" fact and the tab's "visible" fact are true, and stops within 2 s when either goes false.
- [ ] Two users on two panes run two readers that do not affect each other.
- [ ] The last screen is saved as today when the output is hidden or the page closes.
- [ ] No visible change: `verify ui` of the session page's output tab at 1440 and 820, light and dark, before and after, shows the same page.
