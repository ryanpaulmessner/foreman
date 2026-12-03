## Summary

The monitor ticket of the epic "session status you can trust". The session monitor now takes the status of a Claude session from its screen.

```text
each tick, per live Claude pane
  capture the screen when its activity mark changed, or its last decision was
    working, or a confirmation is pending (no capture for a confirmed, unchanged pane)
  decide:
    fresh agent report                              -> its state          signal: report
    "esc to interrupt" under the prompt box, or the
      spinner line with a timer above it            -> working            signal: rule
    a prompt rule matches (permission, question…)   -> waiting + kind     signal: rule
    prompt box on screen, nothing above matches     -> idle (two reads)   signal: screen
    no prompt box, or not Claude                    -> activity rule, 120 s
  fire the existing lifecycle events; write the row only when status or evidence changes
```

Claude Code in tmux keeps the title `✳ …` while it works, so the title is no longer a signal for idle (found in round 1 of this build on a real Claude; redesign approved by Ryan on 2026-12-03). The lifecycle machine does not change. Five nullable columns on `agent_sessions` store the last report and the signal and rule that decided.

## Evidence

- **Before:** working or idle from pane activity only; a permission dialog shows as working; a clock keeps a session working.
  **After, on real Claude Code 2.1.335 in a scratch tmux server:** Working after 0.5 to 1.8 s (plain answer, tool run, a 66 s turn that stays Working), Idle 4.4 to 5.3 s after the turn ends, Waiting 2.7 s after a Bash permission dialog. A background shell clock and a quoted "esc to interrupt" stay Idle (`builds/fm-w7e.2/report-r2.md`).
- Ten working sessions over 100 ticks: zero session row updates.
- 222 focused tests pass. Full suite: the base failures plus one known flaky test that also fails alone on the base.
- Ryan answered the try-it card "Works" on 2026-12-03 (four sessions, one per status).

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Run the migration before the new code serves. Every session's status comes through this path. The prompt rules were checked on Claude Code 2.1.335; a new Claude version can change the screen, and then a session falls back to the activity rule or shows a wrong status until the rules file is updated.
