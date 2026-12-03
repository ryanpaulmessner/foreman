# Self-review against 1c210e8d6eb33d00e1000f2750ae19977a26b2a2

The brief requests review of uncommitted work; HEAD is the base, so the reviewed diff is `git diff <base>` plus the new migration and LiveView test. No commits.

## Standards

Read AGENTS.md, formatter config, and the house baseline. End metadata is written only after the declared lifecycle accepts a transition, under the existing row lock. No new workflow, status machine, dependencies, JavaScript, or CSS. Times retain the shared timestamp component.

Minor: the new fallback comment in `session_live.ex` and capture-source comment in `session_end_reason_live_test.exs` narrate code/test intent. Remove them; name the legacy helper explicitly. No Critical or Important finding.

Declined to judge: existing test failures and existing UI copy outside this diff.

Verdict: Ready with minor cleanup.

## Spec

Decisions 1 and 9: Stop, Park (including idle timeout), missing panes and observed board-agent exits store their reason and prior state. Resume clears metadata. Restart is display-only; detection is explicitly deferred. The brief permits the default-server capture/exit change to remain for the later launcher ticket. The migration is nullable, additive and has no backfill.

Important: `session_live.ex` gives an outstanding card priority over the ended header, so new end reasons are invisible while a question remains open. Keep the question and answer routing, but include the stored end summary in that panel; cover it through LiveView.

Declined to judge: restart detection, batch resume, capture scheduling and launcher exit hooks belong to later tickets.

Verdict: Ready with fixes for the open-question panel.

## Risk

Safety fact: lifecycle writes use the locked current row and share the transaction with Stop/Park effects. Rejected/ignored events do not overwrite metadata, failed pane closes roll it back, and Resume clears it. Proof level 4: lifecycle/control/resume/model-resume/header suites: 110 tests, 0 failures (`evidence/risk-tests.log`).

Migration proof level 4: the isolated preview database successfully migrated up, down one step, then up (`evidence/preview-migration.log`). Existing row survived with both columns null (`evidence/seed-after.log`). Nullable text additions have no rewrite/backfill requirement; PostgreSQL still takes a table DDL lock. Run migration before deploying the new schema; roll code back before dropping columns. No live database was tested or changed.

Cleared: stale callers, repeated observed ends, effect rollback, normal Resume, model Resume, legacy null headers. Existing `model_resume_failed` has no reason among the five specified; it retains the fallback and records `starting` as its previous state.

Declined to judge: live-table lock duration under production load, future restart event interface.

Verdict: Ready; no Critical or Important risk finding. Cheapest pre-merge checks are the named suites and isolated migration cycle.

## Re-review after fixes (same axes, in order)

1. Standards: removed the two comments and named the fallback `legacy_end_reason/1`. No new finding. Ready.
2. Spec: an open-question panel now keeps its question and routing while showing the end reason and shared timestamp. A failing-first LiveView test now passes; rendered at both required widths/themes (`evidence/card-ui.log`, `contact-card.png`). No remaining ticket requirement finding. Ready.
3. Risk: final focused run passed 203 tests, including existing identity, control, resume, model-resume and session-page suites. The final full suite has the exact same 28 failing test names as the untouched base (`comm -3` is empty). The three known flaky suites pass separately: 12 tests. No new risk finding. Ready.

Final: Standards 0 open, Spec 0 open, Risk 0 open. Existing environment/baseline failures and explicitly deferred epic work are listed in report.md.
