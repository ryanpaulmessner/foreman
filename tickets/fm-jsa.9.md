---
id: fm-jsa.9
title: "Prompt reader cannot read a fresh Claude screen: OSC 8 link in the startup notice, reverse-video cursor in the placeholder"
type: bug
status: closed
priority: 2
parent: fm-jsa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-04
closed: 2026-12-04
close_reason: "Merged (71c425b); live proof on a real scratch Claude"
---

Found by the fm-jsa.5 builder on Claude Code 2.1.336 (2026-12-04).

- The startup notice "Auto mode is now Claude Code's default permission mode." has an OSC 8 hyperlink. PromptBox.Ansi.decode/1 refuses any non-SGR escape, so PromptBox.read("claude", ...) returns cannot_read while the notice is on screen.
- The "Try ..." placeholder draws its first letter in reverse video (the cursor), not dim. That would fail the typed-or-suggestion check.

Effect: a Send or Ask to a just-started Claude waits until the notice scrolls off. Safe (no keys typed), but it looks stuck.

Evidence: builds/fm-jsa.5/evidence/live-screen.txt, debug-ready.exs, live-delivery-1.log. The fixture claude-placeholder-ansi.txt has neither case.

## Acceptance
- [ ] The decoder strips OSC 8 sequences; a fixture from the real screen reads as an empty box.
- [ ] A placeholder whose first grapheme is reverse video reads as a suggestion, not typed text.
- [ ] No change for the existing fixtures.
