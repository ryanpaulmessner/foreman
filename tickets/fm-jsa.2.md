---
id: fm-jsa.2
title: "One typing function for every path that types"
type: task
status: closed
priority: 2
parent: fm-jsa
blocked_by: ["fm-jsa.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: 2026-12-04
close_reason: "Merged as PR 47; try-it and merge cards answered"
---

Spec: `docs/specs/safe-send.md`. Design pack: `docs/specs/safe-send.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

One typing function for every path that types (decisions 3 and 9). No new waiting in this ticket: a text that cannot be typed is refused as today.

- One function types a line into a pane. It holds one lock per pane; it checks, just before the first key, that the prompt box is empty (and for queue messages that the agent is idle); it types the text; it reads the box again and presses Enter only when the box holds exactly the typed text. When the box holds other text or cannot be read back, it presses no Enter and returns "not entered". It never deletes text in a pane.
- Every path that types today calls it: queued notes, Send message, card Ask, notes to coordinators and registered sessions, the close-out nag, the three Continue paths, the model-pin lines of a model resume. The Reply box and the digit keys for a question with options keep their own checks and take the per-pane lock only.
- Paths that had their own checks (Continue: pane, pid and screen digest; model-pin: the footer wait) keep them and gain the lock and the read before Enter.

## Interfaces

Consumes: the box readers and the compare function from ticket 1. Produces: the typing function and its results (entered, not entered, refused before any key, failed while typing), used by the queue ticket.

## Rules to keep (from the spec's state table)

- A text is typed at most one time.
- No key is typed without a check, just before it, that the prompt box is empty and the agent is idle.
- Enter is pressed only when the box holds exactly the text the board typed, and the agent is idle.
- When other typing is in the box, no Enter is pressed.
- Two messages are never typed into one pane at the same time.
- A message that was not typed can always be cancelled.
- A board restart does not lose a waiting message and does not type one twice.

## Acceptance

- [ ] With a fake tmux that adds text to the box between the typed text and Enter: no Enter is sent and the result is "not entered".
- [ ] Two callers for one pane at the same time: the texts are typed one after the other, never mixed (test with two processes).
- [ ] Continue, a model-pin line and a close-out nag do not get Enter when the box holds other text.
- [ ] A pane whose box cannot be read (a dialog) gets no key from any path that uses the empty-box check.
- [ ] Every call site of `send-keys` for a line of text in `lib/` goes through the function (a test or a grep check lists the allowed call sites).
- [ ] Existing tests for queued notes, Send message, card Ask and Continue pass.

## Notes
- 2026-12-03 claude: 2026-12-03 (coordinator, found in the review of fm-jsa.1): Claude Code shows grey suggestion text in an empty prompt box (dim, after the prompt glyph and a no-break space). On 2026-12-03, 7 of 18 idle live Claude panes had one. A plain capture cannot tell it from a typed draft, and Enter on such a box submits the suggestion. The typing function must treat a suggestion-only box as empty, and must never press Enter when the box shows a suggestion and not the sent text. fm-jsa.1 round 3 adds the reader for this.
