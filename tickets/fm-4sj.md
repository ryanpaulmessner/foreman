---
id: fm-4sj
title: "review_ui try-it card checks the SHA in repo path, not code_path (ReportSystem commits always refused)"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-13
closed: 2026-11-17
close_reason: "PR #38 merged (6f31aa5)"
---

Found 2026-11-13 by the ai-chat coordinator (work-p8x.60, slice 90).

`foreman ask review_ui work-p8x.60 --url http://localhost:5114 --walkthrough … --sha 40c8beb0bb4a0416a45c2886e56610a3f750e242` is refused with `card_unclear: Missing sha must be a full commit SHA in the repo`.

Cause: `Foreman.TryIt.commit?/2` runs `git -C <repo path> cat-file -t <sha>` with the repo's `path` (`/Users/ryanmessner/dev/work`). For the work repo the code lives at `code_path` (`/Users/ryanmessner/dev/work/ReportSystem`, worktrees under fix-branches/), so every ReportSystem SHA is refused and the push try-it gate can never be met. `TryItGate` (push) diffs in the push worktree, so it works.

Fix: check the SHA in `code_path` when set (or in the worktree the push names), with a test for a repo with code_path.

Also seen: in `walkthrough record` the narration panel ignores its buttons but still intercepts clicks, so app controls under it (right edge, e.g. a chat window) cannot be clicked. Belongs to the skills repo (walkthrough/scripts/browser.cjs): set pointer-events none on the panel host in record mode.
