## Summary

Two small fixes with no page change.

- **Pi session lookup:** when `PI_CODING_AGENT_SESSION_DIR` is set, Pi keeps its session files flat in that folder as `<time>_<id>.jsonl`. The board looked only in the per-folder layout, so it said "The Pi session file is not available" for a session that can be resumed. The lookup now checks both places. The live board does not set the variable and is not affected.
- **File match:** the id must be the whole part after the time in the file name. The old wildcard is gone, so no pattern character in an id can match another file. With more than one match the newest wins.
- **Flaky test:** "a quiet pane goes working to idle" now waits until its real tmux pane shows its output before the first tick. Test change only.

## Evidence

- 9 new tests for both layouts, failing before the change and passing after it.
- The flaky test: reproduced with a slowed pane, then 20 passes in a row and 5 passes while a second full suite loaded the machine.
- Touched suites pass in my own run on the tree merged with main (117 tests). Full suite: no new failures against the base.
- The file name pattern comes from Pi's source (v1.8.0). No real Pi was run with the variable set.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

One lookup function, used by every Resume check for Pi rows. The default layout keeps its behaviour.
