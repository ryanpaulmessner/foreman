## Summary

Part of fm-jsa (one safe way to type into a pane), ticket fm-jsa.1. Nothing in the board calls it yet.

```text
PromptBox.read("claude", capture with colours)   PromptBox.read("pi", plain capture)
  box borders not found, dialog, picker,
    collapsed paste                      -> {:error, :cannot_read}
  no typed text                          -> {:ok, ""}
  only grey suggestion text (Claude)     -> {:ok, ""}
  typed text, rows joined                -> {:ok, text}
  typed text mixed with grey text        -> {:error, :cannot_read}

PromptBox.equal?(a, b)   runs of spaces and line breaks count as one space
```

Real saved screens for Claude Code 2.1.335 and Pi 1.0.0 from scratch sessions (no text from live sessions): empty box, short draft, 1900-byte draft over several rows, permission dialog, question, suggestion, working Pi.

## Evidence

- **Before:** the checks answered only "empty" or "not empty".
  **After:** 25 reader tests pass on the saved screens. Full suite: the same failures as the base (`builds/fm-jsa.1/report.md`).
- Three review rounds against the live panes (result counts only). Round 1 missed a working Pi's labelled border and footers over 4 lines. Round 2 read Claude's grey suggestion text as a draft on 7 of 18 panes. Final: 17 of 17 Claude prompt boxes and 8 of 8 Pi boxes read as empty.

## Merge Danger

**Door:** two-way

**Blast Radius:** none

New modules and fixtures only. The next ticket (fm-jsa.2) is the first caller.
