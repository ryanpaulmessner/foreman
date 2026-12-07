# fm-2a4.6 build report: notify Ryan when a coordinator finishes its turn

Worktree `/Users/ryanmessner/dev/foreman-worktrees/finish-notify`, branch `feat/finish-notify`, base `95b1f58e65f3b2994348cb4ebeb593d64b4e63a7`. All changes are uncommitted. I made no commits, pushes, merges or ticket edits. I did not touch the live board, `foreman_dev`, or Ryan's tmux servers. No real macOS notification was sent. Evidence paths are relative to `/Users/ryanmessner/dev/foreman/builds/fm-2a4.6/`.

## What changed

**New session path beside the card path**
- `lib/foreman/finish_notifications.ex` is a new worker-node GenServer, started after `Foreman.OsNotifications` in `Foreman.Role` worker children.
  - A `sessions_changed` event starts a scan. A 15 s periodic scan catches missed events.
  - The candidates are live idle sessions whose finish (session id, `finished_at`) has no stored decision yet.
  - **5 s wait.** The wait counts from the moment the session became Done: its finish time, or the wake time of its latest session snooze if that is later. Until then, the scan sets one timer per finish. The delay, the clock and the timer can all be replaced (`:delay`, `:now`, `:timer`).
  - **Check at 5 s.** The check reads the row and `label_facts` again and uses the shared rule (`ForemanWeb.SessionState.view/2`, label "Done"), so it confirms the session is still Done, not seen and not snoozed.
  - **Who gets one.** Coordinators (main and epic) get a notification. A build gets one only when `AgentSessions.coordinator/1` is not live.
  - **Text.** Title "<session> finished". Body "<project> · <ticket or kind>". The kind reads "main coordinator", "epic coordinator" or "build". When the project is empty, only the ticket or kind is shown.
- **`Foreman.FinishNotification`** is a new declared machine (`docs/machines/finish_notification.md`). It has the states waiting, notified and skipped, and one `due` event.
  - A snoozed session stays waiting.
  - A finish that is Done, eligible, turned on and recent becomes notified, with the effects `save` and `post`.
  - Anything else is skipped and stored, so it is never sent later. For example, a finish seen within the 5 s and then marked as not seen still sends nothing.
- **Stored key:** a new table `session_finish_notifications` with a unique index on (session_id, finished_at), the state (`notified` or `skipped`), the title, the body and `decided_at`. The insert uses `ON CONFLICT DO NOTHING`, and the notification goes out only when the insert added a row. This is what makes a reload, a restart or a second worker send nothing again. The migration only creates a table, can be rolled back, and is safe while the old code serves. The table has no foreign key, so an insert takes no lock on the session row.
- **macOS channel:** it reuses `Foreman.OsNotifications.post/2`. The only change to the card module is that `post` went from `defp` to `def`. It keeps the card rules: `board.os_notifications` and macOS only. There is no click action.
- **Browser channel:**
  - `ForemanWeb.RequestCount` pushes a separate `finish_snapshot` event. The hook also asks for `finish_sync` on mount and on reconnect. `FinishNotifications.browser/1` lists notified finishes from the last 10 minutes that are still unseen.
  - In `assets/js/browser_notifications.js`, the new `deliverFinishes` uses its own localStorage ledger (`foreman:finish-notifications:v1`), the same Web Lock pattern and the same first-visit baseline as the card path. A click runs `this.js().navigate("/sessions/<id>")`.
  - The card `deliver` function and the `notification_snapshot` and `notification_sync` events did not change.
- **Config:** `board.finish_notifications` (boolean, default true) is in `Foreman.Config.Schema`, with a line in the README config example.
- **Snoozes:** a new `Snoozes.session_woke_at/1` gives the latest wake time of a session snooze.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| With a fake sender, a coordinator that becomes Done sends one notification on each channel after 5 s | `test/foreman/finish_notifications_test.exs:74`. The real monitor tick (`Sessions.reconcile`) sets the finish. The fake clock shows none at +4 s, then one macOS post and one browser entry at +5 s, with the timer set to 5001 ms. A rescan or an event sends no second one. The browser wiring is checked at `test/foreman_web/live/finish_notification_live_test.exs:26`. |
| One that is seen within the 5 s sends none | `finish_notifications_test.exs:134`, which also covers "Mark as not seen" afterwards. `:150` covers a session that is Working again. |
| A build with a live coordinator sends none; a build whose coordinator ended sends one | `finish_notifications_test.exs:159` (live parent, ended parent, no parent) |
| A snoozed session sends none; when it wakes Done, it sends one | `finish_notifications_test.exs:175` (5 s after the wake), `:196` (snoozed during the 5 s) |
| A reload and a board restart send none again for the same finish | Restart: `finish_notifications_test.exs:206`. Reload: the same browser id comes back, at `finish_notification_live_test.exs:26`. The JS ledger sends it once across a reload, at `test/scripts/browser_notifications_test.mjs:27`. In the running preview, the worker was restarted and the sender log did not change (below). |
| `board.finish_notifications = false` sends none, and the config check accepts the key | `finish_notifications_test.exs:240,264` |
| A click on the browser notification opens the session page | `browser_notifications_test.mjs:27`, and the headless browser below |
| Card notifications behave as before (their tests pass unchanged) | `git diff 95b1f58 --stat` shows no change to `os_notifications_test.exs`, `snoozes_test.exs`, `card_snooze_live_test.exs` or `needs_you_live_test.exs`. All of them pass (`evidence/touched-tests.log`). The first test in `browser_notifications_test.mjs` is unchanged and passes. In the browser proof below, the card notification still arrives. |
| Extra: old finishes when the board starts are not sent | `finish_notifications_test.exs:234` |
| Extra: no write to and no lock on the session row; no advisory lock | `finish_notifications_test.exs:297` (telemetry over every query of a decide and send) |
| Extra: migration up and down, unique key, state check | `test/foreman/finish_notification_migration_test.exs:8` |
| Machine doc matches | `test/foreman/fsm_docs_test.exs:50` |

TDD note: I wrote the module before its tests, so there is no red log for the core behaviour. The first test run (`evidence/finish-first-run.log`) failed only on a compile slip. The next run had one real failure: a seen finish was left undecided, so "Mark as not seen" could still send it later. I fixed it by also deciding seen finishes, as skipped.

## Headless browser proof

**Setup**
- Preview: `mix phx.server` on port 4834, web role, `PREVIEW=1`.
- Database: `foreman_finish_notify_preview`. The seed and step scripts refuse any other database (`evidence/guard.exs`).
- Config and paths: `FOREMAN_CONFIG_DIR=/private/tmp/finish-notify/config`. Both tmux sockets were set to `finish-notify-scratch`, which was never started. Stub `claude`, `pi` and `osascript` were first on PATH.
- Worker: a second BEAM (`evidence/worker.exs`) ran `FinishNotifications` and `OsNotifications`, both with a logging runner as the macOS sender.

**Run:** headless Chromium (Playwright), with the Notification API stubbed in the page: permission granted and every call recorded. Script: `evidence/browser-proof.cjs`. Log: `evidence/browser-proof.log`.

```
20:39:53.583Z baseline ledgers set; notifications so far: 0
20:39:56.860Z finished eeed178b-… at 2026-12-04T20:39:56.839838Z
20:40:01.869Z NOTIFICATION {"title":"sessions-attention finished","body":"foreman · fm-2a4","tag":"foreman-session:eeed178b-…:finish:1796416796839838","page":"/sessions"}
20:40:01.894Z delay after finish (s): 5.0
20:40:08.184Z click opened http://127.0.0.1:4834/sessions/eeed178b-…
20:40:16.560Z after reload and navigation, notifications: 1
20:40:18.415Z NOTIFICATION {"title":"Decision · s-1","body":"","tag":"foreman-request-82caa61a-…","page":"/sessions"}
20:40:22.609Z page errors: []
20:40:22.609Z PASS: one finish notification with the right text, click opened the session page, none after reload, card notification as before
```

**macOS logging sender** (`evidence/macos-sender.log`): one finish line and one card line. After I restarted the worker by PID, there were no new lines.

```
2026-12-04T20:40:01.859264Z osascript title="sessions-attention finished" body="foreman · fm-2a4"
2026-12-04T20:40:18.412045Z osascript title="Decision · s-1" body="Ship the finish path?"
```

The `osascript` PATH stub was never called. The stored row is in `evidence/preview-db-rows.txt`: one `notified` row.

**Stopped by PID:**
- Preview beam 73080 (its watcher child 73154 exited with it).
- Worker beam 83288. The first worker, 73087, had already been stopped by PID for the restart check.
- Port 4834 no longer answers. No scratch tmux server exists.

## Review (Standards, then Spec, then Risk; no subagents)

**Standards**
- No Critical or Important findings. The new stateful behaviour is on the declared `Foreman.FinishNotification` machine. The scan applies its effects, and the doc was generated by `mix foreman.fsm.docs`.
- Fixed (Minor): the scan computed the due time twice, which meant two snooze queries per candidate.
- Left (Minor):
  - `deliverFinishes` repeats the shape of the card `deliver`. I kept it separate on purpose, so the card path does not change.
  - The core module calls `ForemanWeb.SessionState.view/2`. That is the one Done rule, and `Foreman.Picker` already depends on its labels.
  - The skip for a snoozed session in the scan is a read-only shortcut. The machine still holds the rule (`snoozed?` stays waiting) when the check runs.

**Spec**
- Every acceptance line is covered (table above). The title, body, channels, click, key and config key match decision 8. The snooze rule matches decision 6.
- Choices the spec does not name, all documented in the moduledoc:
  - A finish that became Done more than 2 minutes before its check is skipped. This prevents a flood of old Done sessions on deploy or after a long stop. The cost: a finish during a board outage longer than 2 minutes is not sent after the restart.
  - The browser list covers 10 minutes.
  - A main coordinator with no project gets the body "main coordinator".
  - `board.os_notifications = false` also mutes the macOS finish notification. The browser one remains.

**Risk** (it interrupts Ryan; a new table; a new config key; concurrency with the monitor)
- **Safety fact:** one row per (session, finish) in the database, with the send only on a successful insert, and no lock or write on `agent_sessions`. Proven at level 4: `finish_notifications_test.exs:206` (restart), `:297` (telemetry over every query) and `finish_notification_migration_test.exs:8` (unique violation). Proven at level 5: the preview worker restart above.
- **Deadlock risk (40P01):** no change to the monitor tick. The notifier runs in its own process, reads without locks, and writes only its own table, which has no foreign key.
- **Deploy:** live idle sessions with old finishes get one `skipped` row each on the first scan and send nothing (`:234`). The migration only creates a table.
- **Cost:** each event runs one anti-join query over live idle sessions, which after the first pass usually returns nothing. Each open tab runs one small join every 3 s, using a partial index on `decided_at`.
- **Timers:** a `:check` clears the timer set, so a timer that fires a little early sets a new one. Extra timers are bounded, because each one fires once at a finish's due time, and the decision is idempotent.
- **Left (Minor):** pressing "Mark as not seen" on an idle session that has no finish stores its idle time as a new finish (fm-2a4.4 behaviour). If that idle time is less than 2 minutes old, it sends a notification. Ryan has to press the button himself, so I left it.

## Final gates

Tests used `MIX_TEST_PARTITION=finish-notify`, `TMPDIR=/private/tmp/finish-notify/`, PATH without the Pi shims, and `--max-cases 4`. There is no `.tool-versions`; OTP is 29.

| Gate | Result |
| --- | --- |
| Touched suites (finish, live, migration, fsm docs, os_notifications, snoozes, session and card snooze, needs-you, session done, role, notification permission) | **184 tests, 0 failures**. `evidence/touched-tests.log` |
| JS script tests | **3 pass**. `evidence/js-tests.log` |
| Base full suite | 2621 tests, 30 failures. `evidence/base-tests.log`, `base-failures.txt` |
| Final full suite | 2639 tests, 28 failures. `evidence/final-tests.log`, `final-failures.txt` |
| `comm -13` base vs final | One name: `LockedReplyTest` "reply keeps its prompt check inside the shared pane lock". It failed on a 5 s `Task.await` for a `board_config` checkout under load. It passes alone 3 of 3 times (`evidence/locked-reply-rerun.log`). It does not touch this code; I count it as a flake. |
| `mix precommit --max-cases 4` | Stops at hygiene `%{operator_path: 1}` (`evidence/precommit.log`). That is the base's own finding in `tickets/fm-4sj.md` at 95b1f58 (`git grep` count 1). My files add none. |
| After hygiene, run separately | `compile --warnings-as-errors` clean, `format --check-formatted` OK, the Python script suite ran 24 tests OK, and the full suite result is above. |

## Open

- `test/scripts/browser_notifications_test.mjs` is not run by `mix precommit`, which runs only the Python suite. I ran it by hand. Possible follow-up: wire `node --test` into precommit.
- This is a new table and a new worker child. A deploy needs the migration (`deploy/board-update`), which needs Ryan's approval.
- No new tickets were filed.
