## Summary

Part of fm-w7e (session status you can trust), ticket fm-w7e.1. The board does not use this yet.

```text
SessionStatus.decide(harness, title, command, screen, report, activity, now)
  fresh agent report                         -> its state        (signal: report)
  claude, title starts with a spinner glyph  -> working          (signal: title)
  claude, a prompt rule matches the live
    bottom of the screen                     -> waiting + kind   (signal: rule)
  claude, title starts with "✳ "             -> idle             (signal: title)
  all other cases                            -> activity rule, 120 s quiet time
```

- `priv/session_status_rules.json`: five prompt rules (tool permission, Bash permission, question, plan approval, MCP input), each with the Claude Code version it was checked on.
- `foreman session explain --file <screen> --title <t> --harness claude [--json]`: runs the decision with no board.
- 8 real saved screens from scratch Claude Code 2.1.335 sessions (no text from live sessions).

## Evidence

- **Before:** no function; the monitor decides from pane activity alone.
  **After:** 81 new tests pass. Full suite: 1751 tests, the same failures as the base (`builds/fm-w7e.1/report.md`).
- Run on 23 live panes by the coordinator (result counts only): 18 idle from the title, 5 non-Claude panes on the activity rule, no crash.

## Merge Danger

**Door:** two-way

**Blast Radius:** none

New modules and one new CLI subcommand. No caller in the board until fm-w7e.2.
