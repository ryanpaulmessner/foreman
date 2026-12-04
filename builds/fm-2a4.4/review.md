# fm-2a4.4 review

Fixed base: `1c07528ba433ada032ea944710d19e851ec84780`. Reviewed the requested uncommitted diff and all new files. HEAD still equals the base. Ran the axes sequentially, without subagents.

## Standards

Read AGENTS.md and the standards baseline, then the changed persistence, observer, UI, test, migration, and machine files.

No Critical or Important findings remain. SessionFinish declares launch, resume, quiet-finish eligibility, question closure, and manual unseen behavior. SessionDisclosure declares remembered folds, manual toggles, and attention overrides. Both generated documents are current. Done itself remains a projection of Idle and the two timestamps, not a new lifecycle state.

The added finish_phase column was approved on decision `ead6b0ae-edc6-4870-b9d9-d74a4c927a3d`. It avoids hiding resume state in status evidence. Both columns are nullable and have no backfill.

Formatting, compilation with warnings as errors, and `git diff --check` pass. No JavaScript dependency, inline script, lifecycle state, notification, or ticket write was added.

Declined to judge: existing mobile navigation height and existing prose outside the changed controls.

Verdict: Ready on Standards.

## Spec

Fixed Important findings during the build:

- Resume loading could record a finish after Working. The approved stored SessionFinish phase now suppresses the first idle even after monitor history is lost. The next turn records its finish.
- A launch whose first Working observation was missed had no finish. The launch phase records its first idle. Review also found that CLI dispatch uses registration, not the launch constructor. `record_dispatch/2` now arms a new or still-starting registered build. `evidence/dispatch-red.log` records the regression before the fix.
- A launch waiting on a question must not record a new finish when the question closes. SessionFinish handles that event separately. `evidence/question-red.log` records the failure before the fix.
- Fold counts at 820 px squeezed the coordinator name away. The narrow layout now puts the counts under the name. The folded matrix was retaken and inspected.

Acceptance evidence covers the finish time, focused terminal, three ways to clear seen, manual restoration, resume and task launch, question closure, visible-label counts, remembered folds and auto-opening, both views, the shared detail badge, and old rows after migration. The strip omits Done when empty. Grid places Done after Waiting without changing Tree order.

A focused output page uses the existing dwell and refresh path to clear a finish. Terminal focus is known to the monitor before its write, so terminal finish and seen times are written together. No new browser-focus transport was added.

Declined to judge: later tickets' session snoozes and finish notifications, plus the epic's half-day operator observation. They are not acceptance gates for this ticket.

Verdict: Ready on Spec for fm-2a4.4. No Critical or Important findings remain.

## Risk

The change reads tmux client facts before pane status and reuses them after reconciliation. It adds nullable columns and two declared machines. It does not add a lifecycle state or change command transport.

The safety fact is that finish recording shares the existing locked state update. Name locks still precede row locks, stale pane and report observations are rejected, and an unchanged Working observation does not write. Proof level 4 comes from the final touched-suite run, 210 tests with no failures. Tests include the existing lock-order, stale-report, replacement-pane, and command-count checks. Migration up and down preserve old rows. Full-suite comparison found no new failing test.

Proof level 5 covers terminal behavior. A real Claude turn became Done 4.411 seconds after its final line. A focused PTY cleared a prior Done mark on the second tick. A subsequent real turn while focused stayed Working until Idle and wrote identical finish and seen timestamps. Logs are `evidence/real-unseen-timing.log`, `evidence/real-focus.log`, and `evidence/real-focused-finish-r2.log`.

Fixed test assumptions exposed by the changed command order. The report-race fake now updates only during capture. Exact command counts remain checked.

CSS-token checking reported only three `grid-` strings. Each is a DOM-id prefix passed as a component attribute or assembled in a test, not a CSS class. The checker skipped eight dynamic values. No added class or variable was found missing. The rendered width and theme checks passed and were inspected.

Declined to judge: the pre-existing production advisory-lock deadlock. No extra lock or second finish write was added. The baseline macOS and CLI failures remain outside this ticket.

Verdict: Ready on Risk. No Critical or Important findings remain. The final gate has 210 passing touched tests, no new full-suite failures, and the unchanged baseline precommit hygiene failure.
