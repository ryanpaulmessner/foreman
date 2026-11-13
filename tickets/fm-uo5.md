---
id: fm-uo5
title: "Try it before push: live preview and walkthrough on the review card"
type: epic
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-13
close_reason: "All tickets done: card (PR #32), gate (PR #33), devserve (PR #31), walkthrough (skills PR #4), close-out (skills, 25637f8); gate on for foreman and work"
---

Spec: docs/specs/try-it.md (approved by Ryan 2026-11-13). Design pack: docs/specs/try-it.design.md.

## Goal
Before a user-facing change is pushed, Ryan goes through the built commit on a running preview, guided by a walkthrough that Claude drives live in his Chrome and that he can replay later, and answers Works. The board refuses the push until he has.

## Non-goals
- The board does not start, stop or launch previews or browsers.
- The walkthrough is not a test suite.
- No change to merge, open_pr or human-merge rules; no gate on non-user-facing tickets.
- The work previews still running today are not removed by this epic.

## Acceptance checks
See the spec, checks 1 to 11.

## Ask-first boundaries
- Registering any devserve app other than foreman.
- Adding the work repo try_it key before the sign-in check passes.
- Removing previews not owned by try-it-* or a build's own name.
- Any board feature that starts or stops processes.
