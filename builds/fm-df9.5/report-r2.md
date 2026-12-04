# fm-df9.5 report, round 2: preview on the merged tree

Worktree `/Users/ryanmessner/dev/foreman-worktrees/picker-done` at HEAD `dbc0edd0364a58efb2fd00fd14010abefe634e2c`. The tree is clean. I made no commit and changed no repo code. The only file I changed is `evidence/browser.cjs`, a test script outside the repo. Evidence paths are relative to this report's folder.

## Preview

- **Stopped by PID:** the round-1 preview, BEAM 55853, `tail` 55852 and wrapper 55851. Its watchers (tailwind 56341, esbuild 56468) stopped with it. Port 4831 was free afterwards.
- **Migrated:** `foreman_picker_done_preview` got one new migration, `20261204193239_add_started_at_to_restart_batch_rows` (`/private/tmp/picker-done/preview/migrate-r2.log`).
  - You expected two. The other new one, `20261204164341`, was already in my base and was applied in round 1. `git diff --name-only 34cc8a5 HEAD -- priv/repo/migrations` lists only `20261204193239`.
- **Started again from dbc0edd**, with the same setup as round 1 (`/private/tmp/picker-done/preview/env`: `PORT=4831`, `PREVIEW=1`, `FOREMAN_ROLE=web`, stub `claude` and `pi`, config dir `/private/tmp/picker-done/preview/config`, both tmux sockets on `picker-done-scratch`).
  - URL: http://localhost:4831/sessions (HTTP 200).
  - Log: `/private/tmp/picker-done/preview/server-r2.log`, with no `[error]` lines.

| PID | Process | Started (2026-12-04) |
|---|---|---|
| 71636 | `sh -c 'tail -f /dev/null \| mix phx.server'` wrapper | 15:14:23 |
| 71637 | `tail -f /dev/null` | 15:14:23 |
| 71638 | BEAM (`mix phx.server`, listens on 4831) | 15:14:23 |
| 71818 | tailwind watcher | 15:14:25 |
| 71819 | esbuild watcher | 15:14:25 |
| 52298 | scratch tmux server `-L picker-done-scratch` (unchanged) | 14:40:11 |
| 52456 | its pane `%0` shell, prints a line every second (unchanged) | 14:40:11 |

To stop the preview, first confirm the PIDs, then stop them by PID:

```sh
ps -p 71636,71637,71638,71818,71819,52298,52456 -o pid=,lstart=,command=
kill -TERM 71638 71637 71636; tmux -L picker-done-scratch kill-server
```

## Seed

To reseed, run from the worktree:

```sh
. /private/tmp/picker-done/preview/env && mix run /private/tmp/picker-done/preview/seed.exs
```

It creates 10 live sessions and 2 pending cards:
- Three sessions are Done. In the Sessions page order they are picker, release, finished-build.
- release-build and keys are waiting on you.
- The other five live sessions are Working or Idle.
- There is also 1 ended session.

I seeded before the browser runs and the recording, and again at the end. Right now three sessions are Done (checked in the database) and two cards are pending.

## Browser checks (browser.cjs)

### Headed runs on the merged tree: 9 runs, 1 full pass

Before your stop message, I ran the old headed script (now `evidence/browser-headed.cjs`) nine times. I have not opened a visible window since then.

| Run | Log | Result | What failed |
|---|---|---|---|
| r2a | `browser-r2a.log` | 4 of 12 | Group 5: the peek's badge was not found after the mark cleared. |
| r2b | `browser-r2b.log` | **12 of 12** | Nothing. |
| r2c | `browser-r2c.log` | 0 of 12 | Group 1: the picker box was not focused (`inactive`). The window did not have OS focus. |
| r2d, r2e, r2g | | 4 of 12 | Group 5: the tree row stayed Done. In r2e the page already reported `focused: false` when the peek opened. |
| r2f, r2h | | 7 of 12 | Group 7: after the script brought the window back to front, the row did not turn Idle. |
| r2i | | 4 of 12 | Group 5: "cleared after 1840 ms". |

**Cause: the test, not the product.**
- **Window focus:** most of the failures come from the headed window losing OS focus. A sampling probe (`evidence/r2-focus-diag.log`, scripts `diag.cjs` and `hdiag.cjs`) showed `document.hasFocus()` turning false 0.5 to 3 s into a check. When it did:
  - the dwell never started, which is correct behaviour;
  - or the page stopped painting DOM updates. Chromium pauses work for a window that is covered.
  - The Sessions page itself was connected and the database was correct.
  - When the window kept focus, the board cleared Done at about 2.0 to 2.3 s, in headless and headed probes alike (`focusprobe.cjs`, `evprobe.cjs`).
- **r2i, a bug in the script:** the clock started after the peek's badge appeared. The dwell starts when the peek mounts, which is earlier, so the 2,000 ms check was too strict. I fixed it: the clock now starts before the page loads, and the script also checks that the mark is still there at 1 s.
- **r2a:** I could not reproduce it in any headless or headed probe. It happened during a focus-loss period, so I count it with the focus failures, but this is not proven.

### Headless on the merged tree: 3 runs, 3 passes

`evidence/browser.cjs` now launches headless Chromium and puts no window on screen. It uses real key presses, and the page reports focus and visibility as follows:

- **Groups 1 to 6, 9 and 10** run with the headless browser's focus emulation, so the page is focused and visible. They test the product end to end.
- **Group 7 (background tab) and group 8 (hidden tab)** set `document.hasFocus` and `document.visibilityState` in the page and send `blur`, `focus` and `visibilitychange`. **They prove the board's side of the rule only.** They do not prove what a real browser reports when the user switches tabs or windows.
- Group 7's second half sets focus back on the tab and checks that the mark then clears.

| Run | Log | Result |
|---|---|---|
| 1 | `browser-r2-headless-1.log` | 12 of 12 PASS, exit 0 |
| 2 | `browser-r2-headless-2.log` | 12 of 12 PASS, exit 0 |
| 3 | `browser-r2-headless-3.log` | 12 of 12 PASS, exit 0 |

Run 3 in detail:
- The Done group sits between Waiting on you and Working, and `d` then Space shows only Done sessions.
- The `?` list shows the `d` filter.
- `n` goes card, card, picker, release, finished-build, then the first card again.
- A focused peek: still Done at 1 s, Idle 2,316 ms after the page started to load, and the Done count went from 3 to 2.
- Closed after 1.2 s: still Done.
- Background tab: still Done after 2.6 s, and cleared 2,318 ms after focus came back.
- Hidden tab: still Done.
- The `d` chip with no Done session shows its empty state.
- With nothing Done, `n` wraps to the first card.
- No console errors.

No browser process of mine is still running.

## Walkthrough

- `walkthrough check`: valid, 7 steps.
- `walkthrough record --url http://localhost:4831` (headless): exit 0 (`evidence/walkthrough-record-r2.log`).
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.5/evidence/walkthrough-r2/page@b5ecba5d5290c9f45039ddb708053716.webm`
- I looked at its frames in `evidence/walkthrough-r2/contact.png`: Done 3, then picker's peek with Done, then Idle, then Done 2 with picker gone from the strip.

## verify ui shots of the picker with an empty box

Both runs are clean: no console, page, network or LiveView errors. I looked at both images.

- **1440x900 light:** `evidence/screens-r2/empty-1440x900-light/` (`01-sessions_empty.png`, `result.json`, `summary.md`). Groups in order: Waiting on you (keys, release-build), Done (finished-build, picker, release with green badges), Working. The chips read Waiting w, Done d, Working k, Idle i.
- **390x844 dark:** `evidence/screens-r2/empty-390x844-dark/`. Same groups. The chips are on one line under the box, and the Done badges read well in dark.

PICKER-DONE DONE
