---
id: fm-uo5.2
title: "Push gate: refuse untried user-facing pushes"
type: task
status: closed
priority: 2
parent: fm-uo5
blocked_by: ["fm-uo5.1"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-13
close_reason: "PR #33 merged (159b94e); deployed"
---

## What to build
Spec decisions 1, 2, 4 and 5. A `try_it = { paths = [globs] }` key on a [[repos]] entry (same glob rules as docs.allow). `ask push` works out the base by the open_pr rule (open PR head of a recorded blocker, else merge_base, else forge default), takes the files changed from the merge-base of base and the push sha, and when any match a UI glob requires a Works review_ui card in the same repo with a url whose sha T has the same UI files as the push sha (tree diff T P matches no UI glob). Else refuse `try_it_missing` with the message in the spec.

`--no-try-it "<reason>"` (non-empty) skips the gate; the push card shows `Not tried: <reason>` as a warning line above the push details.

## Interfaces
Consumes: answered review_ui facts url, sha and outcome "Works" from the card ticket.

## Acceptance
- [ ] Spec checks 1 to 5 pass, in context tests at the push validation with a scratch git repo.
- [ ] A stacked child with no UI change of its own is not gated.
- [ ] After merge: a chore card adds `try_it` paths for foreman (lib/foreman_web/**, assets/**) to foreman.toml.
