# fm-2a4.6 round 2: try-it setup

This round runs HEAD `54c69ffef6d52b30321f33358bfa40edd43aef89` in `/Users/ryanmessner/dev/foreman-worktrees/finish-notify`. The tree is clean: I made no commit and changed no repo code. All scripts are in `/private/tmp/finish-notify/`, and copies are in `evidence/try-it/`.

## Running now

| Process | PID | Started | What |
| --- | --- | --- | --- |
| Preview server | **27503** (`beam.smp`, `mix phx.server`) | Fri Dec 4 15:52:02 2026 | http://127.0.0.1:4834. Web role, `PREVIEW=1`, database `foreman_finish_notify_preview`, config `/private/tmp/finish-notify/config`, both tmux sockets set to `finish-notify-scratch` (never started), stub `claude` and `pi` first on PATH. Log: `/private/tmp/finish-notify/preview.log`. Child: `erl_child_setup` 27570. |
| Worker, **real macOS sender** | **36950** (`beam.smp`, `mix run --no-halt worker.exs`) | Fri Dec 4 15:55:11 2026 | Runs only `Foreman.FinishNotifications`. Its runner calls `/usr/bin/osascript` and logs every send as a `REAL` line in `/private/tmp/finish-notify/macos-sender.log`. Log: `/private/tmp/finish-notify/worker-real.log`. |

- **The real sender is idle.** I sent nothing with it. Before starting it, I reset the seed so that no session had a finish. Twenty seconds after it started, `grep -c REAL macos-sender.log` printed `0`.
- **Stopped by PID:** the logging worker 27510, which I used to test the scripts and to record the walkthrough.
- **No board tick.** The preview has no session monitor, so nothing ends or changes the seeded sessions except the scripts.

**Seed** (fixed ids, `reset.sh`), all Idle with no finish:

| Session | Kind | Notification when it finishes |
| --- | --- | --- |
| `coordinator` | main coordinator | Yes |
| `sessions-attention` | epic coordinator, fm-2a4 | Yes |
| `done-mark` | build of `sessions-attention`, whose coordinator is live | **No** |
| `release-checks` | epic coordinator, ended | (not used) |
| `orphan-build` | build of `release-checks`, whose coordinator ended | Yes |

## Commands for Ryan

1. Open http://127.0.0.1:4834/sessions in your browser. In the left sidebar, click **Turn on notifications** and choose **Allow**. If there is no button, set Notifications for localhost:4834 to Allow in the site settings, then reload.
2. In a terminal:
   ```sh
   /private/tmp/finish-notify/finish.sh coordinator         # after 5 s: "coordinator finished" · "main coordinator", macOS and browser
   /private/tmp/finish-notify/finish.sh done-mark           # Done mark, no notification (live coordinator)
   /private/tmp/finish-notify/finish.sh orphan-build        # after 5 s: "orphan-build finished" · "foreman · fm-3b1.2"
   /private/tmp/finish-notify/finish.sh sessions-attention  # after 5 s: "sessions-attention finished" · "foreman · fm-2a4"
   ```
   - Each run takes a few seconds to start Elixir. It prints the finish time.
   - A click on the browser notification opens `/sessions/<id>`. The macOS notification has no click action.
   - A reload, or running nothing, sends no notification again.
   - Running `finish.sh` again for the same session is a new finish, so it notifies again.
3. Start over: `/private/tmp/finish-notify/reset.sh`.
4. Replay the walkthrough with `walkthrough play /Users/ryanmessner/dev/foreman/builds/fm-2a4.6/walkthrough.json --url http://127.0.0.1:4834`. The script is `/Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs`. In steps 3, 5 and 6, run the named `finish.sh` command before you press Next.
5. Stop everything with `kill 36950 27503` (by PID).

**Database guard.** Both scripts refuse any database but `foreman_finish_notify_preview`, at two points:
- the shell checks `DATABASE_URL`;
- the Elixir guard (`guard.exs`) checks `Foreman.Repo.config()[:database]` before any query.

The Elixir guard was tested with `DATABASE_URL=…/foreman_refuse_probe`. It printed `refusing database "foreman_refuse_probe"`. An unknown session name prints the valid names and exits 1.

## Script test (logging sender only, before the switch)

From `evidence/r2-script-test-sender.log`:

```
20:52:33 finish coordinator        -> 20:52:38.138 LOG osascript ["coordinator finished", "main coordinator"]
20:52:34 finish sessions-attention -> 20:52:39.713 LOG osascript ["sessions-attention finished", "foreman · fm-2a4"]
20:52:37 finish done-mark          -> (none; stored as skipped)
20:52:38 finish orphan-build       -> 20:52:43.840 LOG osascript ["orphan-build finished", "foreman · fm-3b1.2"]
20:52:57 finish coordinator again  -> 20:53:02.314 LOG osascript ["coordinator finished", "main coordinator"]
reset.sh -> 0 stored notifications, 0 finishes; no further sends
```

Each notification came 5.0 s after its finish.

## Walkthrough

- **File:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.6/walkthrough.json`, 7 steps. `walkthrough check` passed: `Valid walkthrough: 7 steps`. The steps:
  1. Open Sessions.
  2. Allow notifications with the board's own "Turn on notifications" control.
  3. Run `finish.sh coordinator`, and what to see after 5 s.
  4. A click opens the session page.
  5. A build with a live coordinator sends none.
  6. A build whose coordinator ended sends one.
  7. A reload sends none.
- **Record:** headless at 1440×900, with the logging worker. It exited 0 with all 7 checks passing (`evidence/try-it/record.log`). Before recording, I ran `reset.sh` and then `finish.sh` for `coordinator`, `done-mark` and `orphan-build`, because the recording cannot run a shell. In the recording, step 4 clicks the row link in place of the notification click.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.6/evidence/try-it/page@e3f67f6af29a25d893358cd3cf6f27ca.webm` (14.6 s). I checked its frames in `evidence/try-it/sheet.jpg`.

## verify ui of /sessions

Both runs were clean: no console errors, page errors, failed requests or 4xx/5xx responses, and LiveView connected. `computed_theme` matched each run. The page showed the state after the scripts: three Done rows and the Done 3 strip.

| Size, theme | Screenshot | Run |
| --- | --- | --- |
| 1440x900 light | `evidence/verify-sessions-1440x900-light.png` | `~/.cache/verify/runs/20261204-155446-ui` |
| 390x844 dark | `evidence/verify-sessions-390x844-dark.png` | `~/.cache/verify/runs/20261204-155449-ui` |

Both runs warned about text contrast on soft second lines, Done labels and the ended row's labels. These styles come from earlier tickets; this ticket adds no page element.
