---
id: fm-jsa.10
title: "Waiting to send says the session is working when it is idle with text in its prompt"
type: bug
status: closed
priority: 2
parent: fm-jsa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-07
closed: 2026-12-07
close_reason: "Merged in PR 79 (6e3cb37). Try-it answered Works on 2026-12-07. Not live until the next board update (one migration)."
---

Found on 2026-12-07 in the real check (builds/fm-jsa.8/report.md, finding 2). When a message is held because the session has a draft in its prompt, the card reads "Waiting to send: <session> is working." The session is idle. The copy is the one in the spec (docs/specs/safe-send.md, UI states), so a change needs Ryan. Proposed line: "Waiting to send: <session> has text in its prompt."

## Acceptance
- [ ] Ryan chose the line for the draft case on a card.
- [ ] The card and the session page show that line when the hold comes from a draft, and the working line only when the session works.

## Notes
- 2026-12-07 claude: Ryan answered card b487ab6f on 2026-12-07: add a line for the draft case.
