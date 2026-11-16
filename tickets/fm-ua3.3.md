---
id: fm-ua3.3
title: "Screenshots go on review_ui cards only"
type: task
status: closed
priority: 2
parent: fm-ua3
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-16
closed: 2026-11-16
close_reason: "PR #34 merged (b1876b6): decision cards refuse screenshot questions"
---

Retro finding 4 (notes/2026-11-13-retro-coordinator-workflows.md). Screenshot questions went out as decision cards. Fix the coordinator memory note that caused it, and add a card lint: a decision card whose text names image files or screenshots is refused with a pointer to ask review_ui.

- [ ] Lint test: decision text with a .png path is refused (card_unclear or a new code)
- [ ] A normal decision card passes
- [ ] Memory note fixed
