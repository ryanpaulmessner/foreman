## Summary

Part of fm-eww (recovery after a restart), ticket fm-eww.1.

```text
agent_sessions
  + end_reason   stopped | parked | exited | pane_gone | restart   (null for old rows)
  + ended_from   the state just before the end

accepted lifecycle end event  -> writes both in the same row update
resume                        -> clears both
ended session page header     -> "Ended 5 min ago. The pane closed."
                                 "Ended 5 min ago. The agent exited."
                                 "Ended 5 min ago. You pressed Stop."
old rows with no reason       -> today's text
```

"restart" is stored only by a later ticket (fm-eww.3); a vanished pane gets `pane_gone` here.

## Evidence

- **Before:** an ended row does not store why it ended; the page guesses from how the last output was saved.
  **After:** 61 touched tests pass; full suite has the same 28 failures as the base (`builds/fm-eww.1/report.md`).
- Screenshots at 1440 and 820, light and dark, for each reason, and a recorded walkthrough. Ryan answered the try-it card "Works" on 2026-12-03.
- Migration up, down, up on a scratch database.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

Two nullable columns on `agent_sessions`, no backfill. Run the migration before the new code serves; revert the code before dropping the columns.
