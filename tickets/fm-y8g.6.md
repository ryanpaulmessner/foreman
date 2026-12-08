---
id: fm-y8g.6
title: "Prove the CLI results on the live board and close the old tickets"
type: task
status: in_progress
priority: 2
parent: fm-y8g
blocked_by: ["fm-y8g.4"]
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: null
close_reason: null
---

Spec: `docs/specs/cli-truth.md`. Design pack: `docs/specs/cli-truth.design.md`. Read both before you start; the decision numbers below are the spec's.

## What to build

Prove the work from outside the code and close the tickets it replaces (spec decision 10 and the outside acceptance check).

- A script that sends 20 asks in a row and counts cards, duplicates and `not_saved` results. Run it against a scratch board in a worktree with an injected reply delay.
- Post the CLI install chore card for Ryan (`deploy/board-update --cli` is his step). After the install, run the script once against the live board while the machine is under load (load average above 10).
- Put both runs in this ticket's evidence folder.
- Close fm-nqk, fm-ua3.14, fm-ua3.16, fm-vg2 and fm-ua3.8 with the matching evidence, and tick acceptance item 2 of fm-hwc.

## Acceptance

- [ ] Scratch board with delay: 20 asks, 20 cards, no duplicate, no `not_saved`.
- [ ] Live board under load after the CLI install: the same result.
- [ ] The five tickets are closed with a reason that names the evidence; fm-hwc item 2 is ticked.
- [ ] `foreman check` passes.

## Notes
- 2026-12-07 claude: 2026-12-07 17:19: live board updated to main 818ad5a (Ryan, card 5a5b2b09: Update now). 14 migrations run; backup at ~/dev/foreman-worktrees/backups/foreman_dev-20261207-pre-update.dump. The live-board checks can start.
- 2026-12-08 claude: 2026-12-07 19:46: live board on main 3deef75 (merge 8d90f0c in the live checkout); CLI at ~/.local/bin/foreman is a MIX_ENV=dev escript of 3deef75 (the prod one from deploy/board-update --cli cannot start). Live 20-asks run can be done.
