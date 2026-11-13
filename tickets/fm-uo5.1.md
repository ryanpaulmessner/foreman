---
id: fm-uo5.1
title: "Review card with a live preview and walkthrough"
type: task
status: closed
priority: 2
parent: fm-uo5
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-13
close_reason: "PR #32 merged (cf00284); deployed"
---

## What to build
Spec decisions 3, 6 and 13 (card side). `foreman ask review_ui` gains `--url`, `--walkthrough <file>`, `--video <file>` and `--sha`. With `--url` the card answers Works / Found a problem; without it the card is unchanged (Looks right / Change it).

- Refuse `card_unclear` when `--url` comes without a walkthrough with at least one step, or without `--sha`; refuse a url that is not http://localhost:<port> or http://127.0.0.1:<port>; refuse a sha that is not a commit in the repo.
- Store a copy of the walkthrough JSON in the facts. The card shows its intro, numbered steps (say, see), the video (`.webm` served like review images), the play command with Copy, and `Ask <session> to walk you through it, or run the player.`
- A declared machine for the preview check (pack, State): unchecked -> up | down, up <-> down, any -> stopped when the card leaves pending. At least one check a minute while pending. Rules: Works only in up; a check never changes the Request state.
- States and copy: the spec's "Card states and copy" table.

## Interfaces
Produces: answered review_ui requests with facts url, sha, walkthrough and outcome answer "Works". The push gate (sibling ticket) reads these.
Consumes: the walkthrough JSON shape from spec decision 13 (the player ticket in the skills repo writes the same shape).

## Acceptance
- [ ] Spec checks 3, 6 and 7 pass (LiveView tests on card ids; screenshots at 1440 and 820, light and dark).
- [ ] Preview down: within 60 s the not-running line shows and Works is disabled; Found a problem stays enabled.
- [ ] A screenshot-only review_ui card behaves exactly as today.
