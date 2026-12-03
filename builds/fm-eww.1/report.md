# fm-eww.1: end reason

## Changed

- Added nullable `end_reason` and `ended_from` text columns, without a backfill.
- The accepted lifecycle transition writes the reason and the locked row's previous state together. Resume clears both; ignored observations leave them intact. Stop/Park effect failures roll them back.
- Ended headers use the stored reason, including when Resume is unavailable. Parked and old null-reason rows keep their existing copy. An open question keeps its priority and now also shows the end summary.
- No restart detection, launch-command changes, commits, pushes, ticket writes or live-board database changes.

Implementation: `lib/foreman/agent_session.ex:38`, `lib/foreman/agent_sessions.ex:181`, `lib/foreman/session_lifecycle.ex:229`, `lib/foreman_web/live/session_live.ex:457` and `:833`.

Ran `MIX_ENV=test mix foreman.fsm.docs Foreman.SessionLifecycle`. The generated machine document is unchanged because no transitions changed.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| Stop, park, pane closed and agent exit store their reasons and previous states | `test/foreman/session_controls_test.exs:132` and `:186` exercise Stop/Park through fake tmux; `test/foreman/session_lifecycle_context_test.exs:182` exercises missing panes through the fake runner, `:240` observes an exited board window through fake tmux, `:75` checks a stale caller, `:85` covers all six live states. Idle timeout: `:227`; Resume clearing: `:258`. |
| Header copy for each reason and old rows | `test/foreman_web/live/session_end_reason_live_test.exs:7` covers stopped/exited/pane_gone/restart, with and without Resume and a conflicting capture source; `:50` covers parked; `:58` covers legacy null metadata; `:30` covers an outstanding question. Shared timestamps retain full time on hover. |
| Reversible migration, no backfill | `priv/repo/migrations/20261203163240_add_session_end_reason.exs:4`; `evidence/preview-migration.log:4` records up/down/up on the scratch database. `evidence/seed-after.log:1`: old row retained, both fields null. |
| Before/after UI at 1440 and 820, light and dark | `evidence/before-ui.log:1`, `evidence/after-ui.log:1`; screenshot directories below. All 28 required captures were clean and visually inspected (after captures inspected together in six full-page contact sheets). |

## Tests and final gate

Commands ran in this worktree with `MIX_TEST_PARTITION=end-reason`, `TMPDIR=/private/tmp/end-reason/`, shims removed from PATH, and `--max-cases 4`. Test database: `foreman_test_end-reasonend-reason`. Created and migrated before testing. No `.tool-versions` exists here; installed Erlang reports OTP 29.

**Failing-first evidence:**
- `evidence/red-lifecycle.log`: Stop's reason was nil instead of `stopped`.
- `evidence/red-reasons.log`: Park, idle timeout, pane gone and observed exit reasons failed their expected values.
- `evidence/red-header.log`: new reason copy was absent from the header.
- `evidence/red-open-card.log`: end summary was absent beside an outstanding question.
- Corresponding passing runs: `green-stop.log`, `green-reasons.log`, `green-header.log`, `green-open-card.log`.

**Final results:**
- `evidence/final-touched.log`: **203 tests, 0 failures**. Suites: lifecycle/context, controls, identity, Resume, model Resume, new end-reason LiveView, existing ended controls, ended cards and session page.
- `evidence/final-tests-reviewed.log`: **5 properties, 1689 tests, 28 failures**. Untouched base: **5 properties, 1670 tests, 28 failures** (`base-tests.log`). `comm -3 base-failures.txt final-reviewed-failures.txt` produced **no output** (`failure-comm.txt`). All failing names are saved in those lists.
- Known flaky suites (CoordinatorIntegrationTest, PaneEnvironmentTest, CLITransportTest) rerun separately after the final suite: **12 tests, 0 failures** (`final-flakes-reviewed.log`). PaneEnvironmentTest failed in both full-suite runs. An earlier final run also had two CLI flakes; both disappeared on isolated rerun and the last full run.
- `mix precommit --max-cases 4` exits 1 at hygiene: `Repository hygiene failed: %{operator_path: 1}` (`precommit-final.log`). The same scanner over the exact base Git blobs reports `%{operator_path: 1}` (`base-hygiene.log`); this is not introduced here. The alias therefore does not reach its later steps; those were run separately.
- `MIX_ENV=test mix compile --warnings-as-errors`: exit 0 (`compile-final.log`). `mix format --check-formatted`: exit 0 (`format.log`). Python script suite: **24 tests, OK** (`python-tests.log`). `git diff --check`: clean.

The unchanged full-suite failures include Linux-only command/journal/inotify behavior on macOS, the existing renamed-window test, launcher availability failures, and the PaneEnvironment flake. They were not changed to hide failures.

## UI evidence

Every directory below is under `/Users/ryanmessner/.cache/verify/runs/` and contains the full-size PNG, result.json and summary.md. Column order is the actual viewport and `phx:theme` local-storage setting. All reported connected LiveViews with zero console/page/network errors. I inspected every image, using the `evidence/contact-*.png` sheets for the after set: text fits, the correct reason appears, and both themes remain readable.

| State | 1440 light | 1440 dark | 820 light | 820 dark |
| --- | --- | --- | --- | --- |
| Before | 20261203-113157-ui | 20261203-113200-ui | 20261203-113203-ui | 20261203-113205-ui |
| Stopped | 20261203-113606-ui | 20261203-113610-ui | 20261203-113612-ui | 20261203-113614-ui |
| Parked | 20261203-113617-ui | 20261203-113619-ui | 20261203-113622-ui | 20261203-113624-ui |
| Exited | 20261203-113626-ui | 20261203-113629-ui | 20261203-113631-ui | 20261203-113634-ui |
| Pane gone | 20261203-113636-ui | 20261203-113639-ui | 20261203-113641-ui | 20261203-113644-ui |
| Restart (seeded, not detected) | 20261203-113647-ui | 20261203-113650-ui | 20261203-113652-ui | 20261203-113655-ui |
| Legacy null reason | 20261203-113658-ui | 20261203-113700-ui | 20261203-113703-ui | 20261203-113705-ui |
| Open question (review fix) | 20261203-114637-ui | 20261203-114640-ui | 20261203-114642-ui | 20261203-114644-ui |

Command pattern: `verify ui /sessions/<id> --base-url http://localhost:4811 --viewport <size> --local-storage phx:theme=<theme> --expect '#session-next-step'` (open question expects `#session-ended-reason`). Exact paths and results are in the UI logs. Session IDs are retained in the result files.

Extra mobile check: restart at 390x844, light `/Users/ryanmessner/.cache/verify/runs/20261203-114748-ui`, dark `/Users/ryanmessner/.cache/verify/runs/20261203-114751-ui`; both clean and inspected. Existing mobile navigation takes the top portion of the screen; the new header fits without overflow.

Also ran `verify ui --matrix`: `/Users/ryanmessner/.cache/verify/runs/20261203-114700-ui`, six clean cells. Its ReportSystem-specific theme override renders both theme labels as light in Foreman, so it is **not** the dark-theme evidence; the explicit `phx:theme` runs above are.

Preview used `foreman_end_reason_preview`, port 4811, web role only, scratch config/discovery directories, both sockets set to `end-reason-scratch`, and stub `claude`/`pi` first on PATH. No real board asks were made. Preview PID **29167** was stopped by PID; process lookup is empty and port 4811 now refuses connections. No manual scratch tmux server was needed.

## Review

Full sequential Standards → Spec → Risk review and re-review: `review.md`.

- **Standards:** two Minor comment issues fixed; named the legacy helper explicitly. No open findings.
- **Spec:** Important finding fixed: open questions hid the reason. Added failing-first test, kept answer routing, and inspected all four required viewport/theme captures. No open ticket findings.
- **Risk:** no Critical/Important findings. Existing transaction/row locks protect prior-state capture and effect rollback. Migration up/down/up and 203 focused tests provide executable evidence. Nullable additions require no backfill but still take a PostgreSQL DDL lock: migrate before deploying new code; revert code before dropping the columns.

Final review gate: **Standards ready; Spec ready; Risk ready**, with the unchanged baseline failures reported above.

## Deferred / not verified

- Default-server agents still stay live on the launcher's "press enter" line until their pane disappears. This ticket stores `exited` where the board already observes an agent exit; the capture-call/launcher integration that ends default-server rows immediately remains for the later epic ticket, as explicitly allowed by the brief.
- Restart detection is not implemented; missing panes get `pane_gone`. Restart header tests/screenshots use a seeded stored reason.
- Production migration lock duration and real paid agent sessions were not exercised. No live-board database or settings were touched.
- Initial progress delivery and the final `foreman report` sender warned that board/spool were unavailable and the event was not saved. One later progress update succeeded. This report remains available at the requested path. Ticket remains for coordinator closure; nothing was committed.

## Try it

The coordinator committed the implementation as `76ec87310d06e93f9f16044379900e7f13e08c0a`. The preview now runs from that commit, and the worktree is clean. I made no commit.

- Preview PID: **74133**, left running for Ryan.
- URL: **http://localhost:4811/sessions**. Check **Show ended** to see the ended rows. The walkthrough does this automatically.
- Database: `foreman_end_reason_preview`.
- Environment: `FOREMAN_SESSION=try-it-fm-eww.1`, `FOREMAN_ROLE=web`, `PORT=4811`. Both tmux sockets use `end-reason-scratch`. Config and discovery paths remain under `/private/tmp/end-reason`; stub `claude` and `pi` remain first on PATH.
- Fresh process inspection confirmed the PID and environment. The Sessions URL returned HTTP 200 after recording.
- Server log: `/Users/ryanmessner/dev/foreman/builds/fm-eww.1/evidence/try-it-server.log`.

### Session pages

| Case | URL | Expected text |
| --- | --- | --- |
| Stopped | http://localhost:4811/sessions/6d86310f-9ce7-4ebd-b2a7-6bcdb90142af | Ended … You pressed Stop. |
| Parked | http://localhost:4811/sessions/c95c1b13-d22e-4b9f-aefe-5a2404848660 | Parked … Its builds keep running. |
| Exited | http://localhost:4811/sessions/23b1ae16-55d1-4086-99bd-9e403eb760cf | Ended … The agent exited. |
| Pane gone | http://localhost:4811/sessions/27b47375-525d-44fb-97aa-fedacf79c9b7 | Ended … The pane closed. |
| Old row, no reason | http://localhost:4811/sessions/c9540ef4-4f06-4a45-87f1-eb270c156ca0 | Ended … with You pressed Stop. on the separate legacy line. |
| Open question | http://localhost:4811/sessions/a023ff88-7d07-406c-b5c5-1d0c7be55e70 | Its question is still open. Ended … You pressed Stop. |

The existing seed rows were retained and their end times refreshed to five minutes before the seed run. The legacy row has null metadata. The open-question row has a pending local request. No board request was sent.

Seed command, run from this worktree:

```bash
source /private/tmp/end-reason/preview-env
export FOREMAN_SESSION=try-it-fm-eww.1
mix run /Users/ryanmessner/dev/foreman/builds/fm-eww.1/evidence/try-it-seed.exs
```

The saved seed script is repeatable and refuses any database other than `foreman_end_reason_preview`. Its output is in `evidence/try-it-seed.log`.

Start command used, after the seed:

```bash
nohup mix phx.server > /Users/ryanmessner/dev/foreman/builds/fm-eww.1/evidence/try-it-server.log 2>&1 &
echo $! > /private/tmp/end-reason/try-it.pid
```

### Walkthrough and recording

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-eww.1/walkthrough.json`.

```bash
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs check \
  /Users/ryanmessner/dev/foreman/builds/fm-eww.1/walkthrough.json
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-eww.1/walkthrough.json \
  --url http://localhost:4811 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-eww.1/evidence/try-it
```

Result: **check passed, 7 steps; record exited 0, all seven checks passed**. Each session-page check matches its expected text, not just the panel's presence. The first step shows ended rows. The recording moves the narration panel aside to click the checkbox, then returns it to the right.

Video: `/Users/ryanmessner/dev/foreman/builds/fm-eww.1/evidence/try-it/page@aa2d9dd54dcf475fb6549aca34df5624.webm`.

Record output: `evidence/try-it-record.log`. Duration: 15.2 seconds. I inspected frames covering the intro and all seven steps in `evidence/try-it/contact.png`; each reason and the open question are readable.

An initial recording failed because the narration panel covered Show ended. The JSON now moves the panel before the click. That failed video remains as `evidence/try-it/page@45a1b2469ba44521ef1861b506463dd4.webm`; it is not the passing recording above.

