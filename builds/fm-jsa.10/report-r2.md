# fm-jsa.10, round 2: the preview restarted from the merged HEAD

There was no code change in this round. The worktree tree is clean (`git status --short` is empty).

**HEAD:** `b0e2a41873ca7fb3c75b03373d9ac62b5a8af8ce` ("Merge remote-tracking branch 'origin/main' into fix/waiting-draft-line"). It sits on top of `e1fd734`, the fm-jsa.10 commit.

## What I did

1. **Stopped the old preview.**
   - I ran `kill 81037`, which was started Mon Dec 7 16:39:50 2026 from the tree before the commit.
   - I confirmed that the PID was gone and that nothing was listening on port 4846.
2. **Migrated the preview database** from HEAD with the same env (`/private/tmp/draft-line/preview/env.sh`).
   - Before that, I confirmed that the database is `foreman_draft_line_preview`.
   - `mix ecto.migrate` exited 0 with "Migrations already up" (`/private/tmp/draft-line/preview/logs/r2-migrate.log`).
   - `mix assets.build` exited 0.
3. **Started the preview** with the same server script: `mix run --no-start --no-halt /private/tmp/draft-line/preview/server.exs`.
   - Its startup checks passed: database, both sockets, and `FOREMAN_ROLE=web`.
   - The seed step printed "seed: already there" (log: `/private/tmp/draft-line/preview/logs/r2-server.log`).
4. **Ran `bash /private/tmp/draft-line/preview/reset.sh`.** All four messages are `waiting` (`evidence/r2-preview-db.txt`):
   - lead is idle. Its card question and its message got a new `prompt_text_at` on the first queue tick, so they show the draft line.
   - dl-build is working. Its two messages have no draft time, so they show the working line.
5. **Recorded the walkthrough headless.**
6. **Took one `verify ui` run** of the draft card at 1440x900, light. I looked at the screenshot: it shows "Waiting to send: lead has text in its prompt." with Cancel.

## URLs

- Draft card (lead): http://localhost:4846/needs-you?card=58c68492-2a67-412d-b0cd-f99329503870
- Working card (dl-build): http://localhost:4846/needs-you?card=558f5ae6-6d5c-4db3-bcc4-eaefccc79382
- Session page, draft line (lead): http://localhost:4846/sessions/978f47e8-e4d2-4d8e-98f3-dd2b1026820b
- Session page, working line (dl-build): http://localhost:4846/sessions/6dbe3a4c-9e90-49a2-b28e-90ca7144a4bc

## PIDs (left running)

| What | PID | Started |
|---|---|---|
| Preview BEAM from `b0e2a41`, on 127.0.0.1:4846 | 57100 | Mon Dec 7 16:57:43 2026 |
| Scratch tmux server `draft-line-scratch` | 79942 | Mon Dec 7 16:39:24 2026 |
| Stub claude, `lead` pane `%0` | 79943 | Mon Dec 7 16:39:24 2026 |
| Stub pi, `dl-build` pane `%1` | 79945 | Mon Dec 7 16:39:24 2026 |

The PID file is `/private/tmp/draft-line/preview/server.pid`. To stop the preview:

```sh
ps -p 57100 -o pid=,lstart=,command= && kill 57100
tmux -L draft-line-scratch kill-server
```

## Walkthrough

- File: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/walkthrough.json`. `check` says it is valid (4 steps).
- Record result: **exit 0, all 4 checks passed** (`evidence/r2-walkthrough-record.log`).
- Video: `/Users/ryanmessner/dev/foreman/builds/fm-jsa.10/evidence/walkthrough-r2/page@e525852bb4fb7eb7ca9af62412d044ac.webm`

## verify ui

- Draft card at 1440x900, light: clean, exit 0 (`evidence/r2-verify-ui.log`).
- Run folder: `/Users/ryanmessner/.cache/verify/runs/20261207-165822-ui`
- Screenshot: `01-needs_you_card_58c68492_2a67_412d_b0cd_f.png`
