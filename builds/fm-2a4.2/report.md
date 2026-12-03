# fm-2a4.2 continuation checkpoint

Not done. Steps 1–5 now have implementations and evidence. The expanded diff still needs the three review axes, the edge-case fixes below, and the final acceptance audit. This supersedes the earlier backend-only handoff.

The last inspected session usage was about 230k tokens before the final checks. This checkpoint is at the requested context threshold. No completion marker is warranted.

## What changed

- Added the `Foreman.Snooze` machine, shared card/session table, constraints, and a partial unique index for one open snooze per subject. Generated docs for Snooze and CardList are current.
- Added preset calculation in the board timezone, timestamp normalization, durable snooze history, Wake, early wake, closure, and reconciliation.
- Kept the full pending query and agent JSON unchanged. Added `Requests.pending_visible/0` and wired Needs you, nav/title count, drawer, browser snapshots, OS notifications, and the Sessions waiting strip to exclude snoozed cards.
- Kept session lifecycle open-card counts full. Session labels show soft Waiting on you and the snooze time when all their cards are snoozed.
- Wired startup and the board tick to reconciliation with an injectable clock. Card reply and ask update wake early; closure ends the snooze in the request transaction.
- Native notification claims persist on the snooze row. Claims use the project lock and recheck pending state, the latest wake, and absence of another snooze. Browser notifications use a durable per-wake ledger identity. Both channels use `Back from snooze: <question>`.
- Added the Needs you Snooze menu, preset clock labels, result line, Undo, folded group, Wake, empty text, and error line. CardList owns result/error state and expiry. Browser-native details elements own disclosure state.
- Shared request summaries show pending plus `snoozed until <time>` on ticket panels. The session badge uses the board timezone.

## Fresh gate results

All Mix commands used this worktree, `MIX_TEST_PARTITION=card-snooze`, `/private/tmp/card-snooze/`, and PATH without the Pi shims. Test database: `foreman_test_card-snoozecard-snooze`.

- Baseline: 5 properties, 1832 tests, 27 failures.
- Current full suite: 5 properties, 1865 tests, 27 failures.
- Sorted failure names match exactly. Both `comm` differences are empty.
- Touched-suite run: 205 tests, 0 failures.
- CardListLiveTest rerun: 19 tests, 0 failures. Its database-failure test needed its existing Mimic stub moved from `pending` to `pending_visible`; the final full suite includes that fix.
- Browser notification fake-sender test: 1 passed, using Node's built-in test runner. No package setup was added.
- Compile with warnings as errors, format check, and `git diff --check` passed.
- `mix precommit --max-cases 4` still stops on `%{operator_path: 1}`. The base already contains that match in `tickets/fm-4sj.md`; the ticket was not changed.
- Migration rollback/reapply passed in the isolated test database, including the added `os_notified_at` column. No backfill or alteration of approval_requests is needed.
- `verify css-tokens` is clean: 61 checked, 2 dynamic skips. Pass the explicit binary `_build/tailwind-macos-arm64-4.1.12`; the tool's default discovery misses the versioned filename.

Current logs are in `evidence/ui-checkpoint/`. Earlier baseline logs and the known flaky-suite reruns are in `evidence/backend-handoff/`. The latest full-suite failures are the same platform/tool failures as the baseline. PaneEnvironmentTest failed in isolated reruns but passed in both full suites; CoordinatorIntegrationTest and CLITransportTest passed in their earlier rerun.

## Acceptance evidence

| Check | Evidence |
| --- | --- |
| Hidden from list, drawer, nav/title, browser snapshot | `test/foreman_web/live/card_snooze_live_test.exs:94` |
| Hidden from native notifications | `test/foreman/os_notifications_test.exs:68` |
| Full pending remains unchanged | `test/foreman/snoozes_test.exs:181` |
| Timed wake and startup/tick recovery | `test/foreman/snoozes_test.exs:37`, `:51` |
| Ticket remains pending with annotation | `test/foreman_web/live/card_snooze_live_test.exs:71` |
| Undo, result, group, empty text | `test/foreman_web/live/card_snooze_live_test.exs:22` |
| Expired Undo and Wake | `test/foreman_web/live/card_snooze_live_test.exs:38` |
| Agent reply/update wake | `test/foreman/snoozes_test.exs:68`, `:75`; live reply at `card_snooze_live_test.exs:59` |
| One native notification per wake across restart | `test/foreman/os_notifications_test.exs:77` |
| Stable browser wake identity on reload | `test/foreman_web/live/card_snooze_live_test.exs:79`; delivery/dedup in `test/scripts/browser_notifications_test.mjs:8` |
| Answer/withdraw ends snooze | `test/foreman/snoozes_test.exs:81`, `:88` |
| Under-15-minute cutoff and timezone | `test/foreman/snoozes_test.exs:135` |
| Failure copy keeps the card | `test/foreman_web/live/card_snooze_live_test.exs:52` |
| Agent JSON unchanged; answer works | `test/foreman/snoozes_test.exs:191`, `:81`; existing request API suite passes |
| Reversible migration | `evidence/ui-checkpoint/migration-roundtrip.log` |
| Browser states | Screenshot inventory below |

The exact snoozed CLI wait path, all-kind coverage, and waiting-without-card regression still need explicit acceptance tests. Existing suites pass, but that is not the same evidence.

## Browser evidence

The isolated preview used port 4814 and database `foreman_card_snooze_preview`, `PREVIEW=1`, web role only, a scratch config directory, and both tmux socket settings pointed at `card-snooze-scratch`. Stub pi/claude were first on PATH. No scratch tmux server was needed. Preview PID 31806 and the owned Playwright browser PID 34811 were stopped by PID. Port 4814 had no listener afterward.

Before-state verify runs, all clean and inspected:

- 1440 light: `~/.cache/verify/runs/20261203-134926-ui`
- 1440 dark: `~/.cache/verify/runs/20261203-134930-ui`
- 820 light: `~/.cache/verify/runs/20261203-134932-ui`
- 820 dark: `~/.cache/verify/runs/20261203-134935-ui`

After-state verify runs for the snoozed empty page and ticket annotation, all clean:

- 1440 light: `~/.cache/verify/runs/20261203-135826-ui`
- 1440 dark: `~/.cache/verify/runs/20261203-135831-ui`
- 820 light: `~/.cache/verify/runs/20261203-135835-ui`
- 820 dark: `~/.cache/verify/runs/20261203-135839-ui`

`verify ui` has no click setup, so a Playwright script exercised the click-only states separately. Its source is in `evidence/ui-checkpoint/screenshots.mjs`. `evidence/ui/results.json` records 24 screenshots, no page/console errors, and equal row heights before/after hover at every width/theme.

Each of these six files exists for every prefix `1440-light`, `1440-dark`, `820-light`, and `820-dark`:

- `<prefix>-menu.png`
- `<prefix>-result-folded.png`, covering the result with Undo and the folded group
- `<prefix>-group-open.png`, covering Wake
- `<prefix>-error.png`
- `<prefix>-empty.png`
- `<prefix>-ticket.png`

All are in `evidence/ui/`. I inspected the labeled review sheets for every cell and the recaptured empty/ticket images. The original 1440 light ticket image was also inspected at full size. Menus fit at both widths, labels remain readable, and the group/action layout does not change row height on hover. The first preview run exposed an invalid chore fixture with missing steps; the scratch data was fixed and the final run had zero errors. No production code was weakened for the fixture.

The remote mockup redirected to a challenge page and returned 403. Comparison against that artifact remains unavailable. No challenge bypass was attempted.

## Exactly what remains

1. **Fix and regression-test stale result timers.** `lib/foreman_web/live/needs_you_live.ex:594` still schedules `{:line_expired, request_id}`. Snooze, Undo/Wake, then snooze the same card again within ten seconds can let the first timer remove the second result early. Bind snooze result expiry to its generation, and ignore an old timer. Preserve existing non-snooze result tests.
2. **Handle snoozing from another tab.** `needs_you_live.ex:512` still builds ordinary `closed_info` when an open card leaves the visible query. A snooze in another tab can produce the misleading "This card closed elsewhere" line. Detect the persisted snooze and show the snooze outcome, not closure. Test two LiveViews and early wake while either result is visible.
3. Add explicit stale-Undo-after-resnooze, cross-connection snooze/wake/closure, all-card-kind, snoozed wait API/CLI, and waiting-without-card acceptance tests. The existing expected `{snooze_id, until}` check prevents an old Undo waking a changed snooze, but lacks the dedicated test.
4. Run Standards, Spec, then Risk on the entire working diff against `a4fc36103a0aa81238db73711cf15b7d90c53399`. No review of the expanded UI/notification diff has been completed. The earlier backend review is not approval for this diff. Fix every Critical and Important finding.
5. Review notification delivery races and the claim-before-side-effect policy explicitly. Claims survive restart, but a process crash after claim and before native posting can lose that notification. This matches the browser ledger's existing fail-closed policy; the spec's exact guarantee still needs review.
6. Verify that all non-attention pages use the shared annotated summary. Ticket panels are covered; epic/initiative/This week each need a named test or code-path citation. Consider batching summary snooze reads if the review finds the per-card query costly.
7. Run `verify ui --matrix` for the house mobile requirement. The brief's two widths and themes are captured, but 390-wide evidence is not. Re-capture any changed states after fixes. The remote mockup is still inaccessible.
8. Rerun compile, formatting, focused suites, browser tests, migration roundtrip as needed, full suite plus `comm`, and `mix precommit`. Overwrite this report with final evidence and review findings. Print the done marker only after the required gates hold.

## Correction to the first handoff

I guessed at context pressure and stopped too early. The coordinator correctly required continuation. A proposed check for the coordinator to file, since this builder must not create tickets:

- check: relay/report guard requiring measured session context usage for a context-limit handoff
- blocks: a context handoff report while the attached build is at 58%, as in the first report here
- passes: a context handoff with measured usage at or above the configured 85% threshold

The final best-effort report event was refused because the board is already at `reported`; it names `foreman review fm-2a4.2` as the coordinator's next command. This report file is updated in place. No stage workaround was attempted.

No commits, pushes, merges, deploys, or ticket edits were made. Generated Playwright artifacts were moved out of the checkout into `/private/tmp/card-snooze/playwright-artifacts`; no harness directory remains in the worktree.
