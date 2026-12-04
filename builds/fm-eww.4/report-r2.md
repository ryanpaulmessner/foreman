# fm-eww.4 round 2: preview on the merged HEAD

The preview now runs from HEAD `b39c0efe38285aaeaee485ca7849db99fb6841e7`; the tree was clean. I made no commit and changed no code.

## Preview

- **Stopped:** old preview PID 41874 (started Fri Dec 4 15:08:13 2026), by PID.
- **Migrated:** `mix ecto.migrate` on `foreman_restart_resume_preview` printed "Migrations already up". The merged branches add no migration. Log: `evidence/r2-migrate.log`.
- **New preview PID 63381**, started Fri Dec 4 15:12:20 2026.
  - URL: http://localhost:4830/sessions
  - Same all-role setup: `FOREMAN_ROLE=all` and no `PREVIEW`, from `/private/tmp/restart-resume/preview-env`. Stub `claude` and `pi` are first on PATH, both tmux sockets point at the scratch server, and `FOREMAN_URL` points at the preview.
  - Log: `/private/tmp/restart-resume/logs/preview-server-r2.log`.
- **Scratch tmux server** `tmux -L restart-resume-scratch`: **PID 68266**, started Fri Dec 4 15:13:43 2026. The final seed made it again.
- **Database:** `foreman_restart_resume_preview`.

## Seed

- **Command**, run from the worktree while the preview runs: `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/evidence/try-it-seed.sh`. `ROUND=<n>` is optional and only tags the Pi session ids.
- **Before the recording:** `evidence/r2-seed-1.log`. The banner was offered with 6 rows and Resume 4 sessions.
- **After the recording (the state now, fresh for Ryan):** `evidence/r2-seed-final.log`. The banner is offered with 6 rows:
  - demo-main, demo-epic, demo-build-1 and demo-build-2 are checked.
  - demo-build-paid is not checked: paid model.
  - demo-no-id has no checkbox: "The board has no conversation id for it."
  - Resume 4 sessions is on.

## Walkthrough

- **File:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/walkthrough.json`. `check` passed with 7 steps.
- **Record:** exited 0 with all 7 checks passing (`evidence/r2-record.log`).
  - The rows started in order: demo-main 15:13:03, demo-epic 15:13:05, demo-build-1 15:13:08 (`evidence/r2-record-rows.log`).
  - All three were resumed.
  - demo-build-2 was unchecked and stayed waiting.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-eww.4/evidence/try-it-r2/page@ec658b7aa9892d7417e0c3c0fe32d277.webm` (19.5 s). I looked at the frames in `evidence/try-it-r2/contact.png`: "Resuming 1 → 2 → 3 of 3…", each row went from Starting… to Resumed, then "3 resumed, 0 not resumed.", then Dismiss.

## Shots (offered banner)

Each run is `verify ui /sessions --base-url http://localhost:4830 --viewport <size> --local-storage phx:theme=<theme> --expect "#restart-banner[data-state='offered'] #restart-resume:not([disabled])"`. The list is in `evidence/r2-shots.log`.

| Size and theme | Run folder | Result |
|---|---|---|
| 1440x900 light | `~/.cache/verify/runs/20261204-151350-ui` | clean, exit 0 |
| 390x844 dark | `~/.cache/verify/runs/20261204-151353-ui` | clean, exit 0 |

I looked at both:
- **1440x900 light:** "6 sessions ended when tmux restarted, just now." with Resume 4 sessions (on) and Dismiss, and the rows in columns.
- **390x844 dark:** each row takes two lines, and the paid-model note and the reason are readable.

## Processes

I stopped only PID 41874, by PID. Left running for you: preview PID 63381 and scratch tmux server PID 68266.
