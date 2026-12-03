# fm-2a4.2 round 2 report

Completed the remaining implementation and checks. No commits, ticket changes, pushes, merges, or live-board changes.

The final focused run passed 210 tests. The full run had 5 properties, 1885 tests, and the same 27 failures as base `a4fc36103a0aa81238db73711cf15b7d90c53399`. Both failure-name `comm` differences are empty. `mix precommit` still stops on the base's repository-hygiene finding in `tickets/fm-4sj.md:22`.

Evidence paths below are relative to `/Users/ryanmessner/dev/foreman/builds/fm-2a4.2/`. Source citations refer to this worktree.

## Round 2 changes

- Bound snooze result timers to the result generation. An old timer no longer removes a second snooze's Undo. See `lib/foreman_web/live/needs_you_live.ex:388` and `:620`.
- Detected persisted snoozes when an open card disappears in another tab. The tab now takes the existing CardList snoozed transition instead of showing closure. See `lib/foreman_web/live/needs_you_live.ex:521`.
- Added explicit stale-Undo, all-kind, CLI wait, waiting-without-card, timed-count restoration, closure-notification, and independent-connection tests.
- Found and fixed a missing reader during the final audit. This week showed request IDs but no pending-card snooze annotation. Expanded weekly tickets now use the shared `RequestCard.summary`. See `lib/foreman_web/live/week_live.ex:46` and `:239`.
- Kept the round 1 table, machine, query interfaces, and durable notification claims. No machine changed in round 2, so no generated machine document changed.

The timer, other-tab, and weekly-summary regressions each failed before their fixes. Logs are `evidence/r2/r2-red-timer.log`, `r2-red-tabs.log`, and `r2-red-week.log`. Green logs are `r2-green.log`, `r2-green-week.log`, and the final `r2-focused.log`.

## Acceptance evidence

| Ticket requirement | Test or evidence |
| --- | --- |
| Snooze hides the card from Needs you, nav, title, drawer, and notifications | `test/foreman_web/live/card_snooze_live_test.exs:149`; `test/foreman/os_notifications_test.exs:68` |
| Fake-clock expiry restores the card and counts | `test/foreman_web/live/card_snooze_live_test.exs:119`; `test/foreman/snoozes_test.exs:111` |
| Ticket stays pending with its snooze time | `test/foreman_web/live/card_snooze_live_test.exs:111` |
| Waiting-without-card still counts snoozed cards | `test/foreman/waiting_without_card_test.exs:103`, covering both merge work and stuck work |
| Undo within 10 seconds restores the card | `test/foreman_web/live/card_snooze_live_test.exs:22` |
| Expired Undo cannot wake it, but Wake can | `test/foreman_web/live/card_snooze_live_test.exs:59` |
| An old timer cannot shorten the next Undo | `test/foreman_web/live/card_snooze_live_test.exs:38` |
| Stale Undo cannot wake a changed time or new snooze | `test/foreman/snoozes_test.exs:22` |
| Agent reply and ask update wake immediately | `test/foreman/snoozes_test.exs:142`, `:149`; two-tab reply coverage at `test/foreman_web/live/card_snooze_live_test.exs:80` |
| One native notification per wake, none after notifier restart | `test/foreman/os_notifications_test.exs:88` |
| Browser notification identity survives reload and deduplicates | `test/foreman_web/live/card_snooze_live_test.exs:134`; `test/scripts/browser_notifications_test.mjs:8` |
| Answer or withdrawal ends snooze without waking | `test/foreman/snoozes_test.exs:155`, `:162`; fake-sender closure test at `test/foreman/os_notifications_test.exs:77` |
| Startup retains snoozes and wakes overdue ones | `test/foreman/snoozes_test.exs:125`, with an injected clock and the real Runtime startup/tick path |
| Choices use board timezone and omit times under 15 minutes away | `test/foreman/snoozes_test.exs:209` |
| Failed snooze keeps the card and shows exact error copy | `test/foreman_web/live/card_snooze_live_test.exs:73` |
| Agent wait stays pending and receives the normal answer | `test/foreman/snoozes_test.exs:58`, running CLI wait through a fake HTTP boundary backed by real AgentCommands; unchanged JSON at `:265` |
| Migration reverses with no backfill | `evidence/r2/r2-migration.log:1`; the migration only creates the snoozes table, constraints, and indexes |
| All eight card kinds support snooze | `test/foreman/snoozes_test.exs:38` |
| Shared card/session machine covers every spec row | `test/foreman/snooze_test.exs:5`, `:15`, `:19`, `:23`, `:27`, `:31`; session persistence at `test/foreman/snoozes_test.exs:191` |
| Independent connections serialize snooze, Wake, notification claim, and closure | `test/foreman/request_commit_test.exs:38`, `:46`, `:58`, `:71` |
| Sessions strip excludes snoozed cards but session remains waiting with soft annotation | `test/foreman_web/session_tree_test.exs:67`, `:76` |
| Epic and initiative readers retain annotated pending cards | `lib/foreman_web/live/epic_live.ex:329`, `lib/foreman_web/live/initiatives_live.ex:594` use TicketDetail.sheet; `lib/foreman_web/components/ticket_detail.ex:55` uses full Requests.for_ticket, and `:351` renders the annotated summary |
| This week retains annotated pending cards | `test/foreman_web/live/week_live_test.exs:34`; six browser captures below |
| UI states at 1440 and 820, light and dark | Round 1 before evidence and round 2 after evidence below, also checked at 390 |

## Browser evidence

The preview ran on port 4814 against `foreman_card_snooze_preview`, with web role only, runtime disabled, scratch config and stub launchers. Both tmux socket settings named `card-snooze-scratch`. No tmux server was started. Preview PIDs 55879 and 16123 were stopped by PID. Port 4814 had no listener after cleanup. Each Playwright script closed its browser.

Round 1's before captures remain at these verify folders, as recorded in `report.md`:

- `~/.cache/verify/runs/20261203-134926-ui`, 1440 light
- `~/.cache/verify/runs/20261203-134930-ui`, 1440 dark
- `~/.cache/verify/runs/20261203-134932-ui`, 820 light
- `~/.cache/verify/runs/20261203-134935-ui`, 820 dark

Round 2 recaptured all requested states. For every prefix `1440-light`, `1440-dark`, `820-light`, `820-dark`, `390-light`, and `390-dark`, `evidence/r2/ui/` contains:

- `<prefix>-menu.png`
- `<prefix>-result-folded.png`, with Undo and folded Snoozed group
- `<prefix>-group-open.png`, with Wake
- `<prefix>-error.png`
- `<prefix>-empty.png`
- `<prefix>-ticket.png`
- `<prefix>-week.png`, with the expanded weekly pending summary

I inspected every cell in the six labeled `review-<width>-<theme>.jpg` sheets and `review-week.jpg`. Menus fit, the result and error copy are readable, and the group actions remain accessible at all three widths. Row heights before and after hover are equal in every captured width/theme. The script recorded no console or page errors. Weekly captures also assert no page overflow. See `evidence/r2/ui/results.json:1` and `week-results.json:1`.

`verify ui --matrix` ran for Needs you and the ticket annotation:

- `~/.cache/verify/runs/20261203-142447-ui`, app light
- `~/.cache/verify/runs/20261203-142529-ui`, app dark

Both matrices were clean for layout, network, and LiveView health. The app uses `phx:theme`, so each matrix explicitly set that key. Separate Playwright captures establish the actual app theme. `verify` reported contrast warnings on existing shell/detail text, not layout failures. The weekly folded-page matrix also ran at `~/.cache/verify/runs/20261203-143325-ui`; the expanded summary is proved by the separate six captures.

The mockup was unavailable as stated in the brief. I used the approved UI states and design pack. No mockup access workaround was attempted.

## Whole-diff review

Reviewed the complete diff against `a4fc36103a0aa81238db73711cf15b7d90c53399`, including round 1 and all round 2 edits. Ran Standards, Spec, then Risk without subagents. Details are in `evidence/r2/review.md:1`.

### Standards

No Critical or Important findings remain. State changes use declared machines and UI collections use the existing streams. A minor query-cost note remains: request summaries read snoozes per card, and session facts read per session. Weekly details load only for expanded tickets. Batching can be considered if measured panel size or query cost warrants it.

### Spec

Fixed three Important findings: stale result timers, misleading closure in another tab, and the missing This week annotation. Filled the explicit acceptance gaps listed above. No scope expansion into pins, Done, finish notifications, or session snooze controls.

### Risk

The safety fact is verified with independent database connections: card snooze writes and closure use the same project lock. Snoozing does not alter the pending request or agent JSON. Concurrent puts keep one open row, concurrent wakes produce one wake, and two native claimers return exactly one success. An enclosing transaction rollback also restores the snooze.

Native posting deliberately claims before the OS side effect. A crash after claim and before posting can lose that notification. This fail-closed rule is accepted by the brief, matches the browser ledger policy, and has no retry. Claims recheck pending state, absence of another open snooze, latest wake, and claim status. Notifications already authorized before a later snooze cannot be recalled from the OS.

The new table needs no backfill and does not alter approval_requests. Rollback and reapply passed. No Critical or Important risk findings remain.

## Final gate

All Mix commands ran in this worktree with `MIX_TEST_PARTITION=card-snooze`, `TMPDIR=/private/tmp/card-snooze/`, and Pi shims removed from PATH. OTP reports 29; this checkout has no `.tool-versions`.

| Command | Result |
| --- | --- |
| `MIX_ENV=test mix ecto.migrate` | Already current at start |
| `MIX_ENV=test mix ecto.rollback --step 1` then `mix ecto.migrate` | Passed in the isolated test database |
| `mix compile --warnings-as-errors` | Passed |
| `mix format --check-formatted` | Passed |
| Focused suites with `mix test ... --max-cases 4` | 210 tests, 0 failures |
| `node --test test/scripts/browser_notifications_test.mjs` | 1 test passed |
| `mix test --max-cases 4` | 5 properties, 1885 tests, 27 baseline failures |
| Both `comm` comparisons against baseline failure names | Empty |
| `mix precommit --max-cases 4` | Same baseline hygiene failure, `%{operator_path: 1}` |
| `verify css-tokens` against the required base | 63 tokens checked, 2 dynamic skips, no findings |
| `git diff --check` | Passed |

The full failure list is `evidence/r2/r2-full-names.txt:1`. It exactly matches `evidence/backend-handoff/baseline-names.txt`. Final logs are `r2-full-final.log`, `r2-focused.log`, `r2-precommit.log`, `r2-compile.log`, `r2-format.log`, `r2-browser.log`, and `r2-css.log` under `evidence/r2/`. CoordinatorIntegrationTest, PaneEnvironmentTest, and CLITransportTest were not failures in either round 2 full run.

## Open notes

- No ticket acceptance item remains open under the brief's accepted baseline-failure and notification policies.
- Native notifications used a fake sender. No real desktop notification was sent for verification.
- The CLI wait acceptance test exposes existing blank `error:` and `hint:` stderr lines for request snapshots whose `kind` is a card kind. Its JSON stays pending while snoozed and returns the answer correctly. `CLI.diagnostics/1` predates this diff; this is separate follow-up work, not changed here.
- WeekLive already omits the shared count assigns when calling Layouts.app. Its shell count behavior is an existing issue outside this snooze diff. The shared RequestCount hook itself uses pending_visible, and Needs you count restoration is tested.
- The coordinator owns any follow-up tickets and commit. This session created neither.
- The best-effort report event was refused because the ticket is already at `reported`. The CLI names `foreman review fm-2a4.2` as the coordinator's next command. The report file is saved; no stage workaround was attempted.
