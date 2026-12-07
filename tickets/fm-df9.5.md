---
id: fm-df9.5
title: "Use \"Done\" in the n key, the picker and the peek"
type: task
status: closed
priority: 2
parent: fm-df9
blocked_by: ["fm-2a4.4","fm-df9.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: 2026-12-07
close_reason: "Merged in PR 70: Done sessions in the n key, the picker and the peek; try-it answered Works"
---

Spec: `docs/specs/sessions-navigation.md`. Design pack: `docs/specs/sessions-navigation.design.md`. Read both before you start; the decision numbers below are the spec's. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. The foreman repo has no JavaScript package setup and no JavaScript test runner; do not add one.

## What to build

The parts of this spec that need the "Done" state of the Sessions attention spec (`docs/specs/sessions-polish.md`, ticket `fm-2a4.4`).

- `n`: after the last pending card it goes to the sessions that are Done, one by one, on the Sessions page with the peek open; then the first card again.
- Picker: a Done group between Waiting on you and Working, and the `d` then Space chip.
- Peek: a peek shown for 2 s in a focused, visible browser tab counts as seeing the session (the seen rule of that spec), so its "Done" mark clears.

## Acceptance

- [ ] `n` with no cards and one Done session opens that session's peek on the Sessions page; with one card and one Done session it goes card, session, card.
- [ ] The picker lists Done sessions in their group, and `d` then Space shows only them, with a chip.
- [ ] A Done session shown in a peek for 2 s in a focused tab becomes Idle; in a background tab it stays Done.
- [ ] The `?` list and the picker's chips show the `d` filter.
