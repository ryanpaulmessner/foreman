# fm-2a4.11 + fm-c0i + fm-w7e.7 build report: three small display fixes

Worktree `/Users/ryanmessner/dev/foreman-worktrees/ui-polish`, branch `fix/ui-polish`, base `818ad5ac8d0830e746f7db5b0e259dabcb986063` (HEAD is still the base). All changes are uncommitted. I made no commits, pushes, merges or ticket edits. I did not touch the live board, `foreman_dev`, Ryan's tmux servers or other worktrees. No macOS notification was sent: the preview config has `board.os_notifications = false`, and the stub `osascript` log `/private/tmp/ui-polish/osascript.log` was never written. Evidence paths below are relative to this folder (`evidence/`).

## What changed (7 lib/asset files, 1 test file changed, 1 new; `evidence/diff.patch`)

**fm-2a4.11, Done badge contrast**
- `assets/css/app.css:68-69`: a new rule, `.bb-state-done { color: light-dark(color-mix(in oklab, var(--success), black 17%), var(--success-soft-foreground)); }`. The Fluxon theme mixes 15% black into the success colour for this text (`--success-soft-foreground`). 17% is the smallest whole step that passes (16% gives 4.43:1). Dark uses the existing token, so it does not change. No token fits as is: changing `--success-soft-foreground` itself would also change the success badges on Settings, Epic and Initiatives.
- `lib/foreman_web/session_state.ex:267-268,277`: the shared state badge adds `bb-state-done` when the label is Done, in the same way it adds `bg-sunken` for Idle. This badge is used for tree rows, grid cards, pinned rows, the session page, peek, picker, session links and the coordinator line. So the fix applies everywhere the Done badge is shown, and to no other badge.
- The hue stays the same: the computed text colour goes from oklab(0.533, -0.1417, 0.0844) to oklab(0.520, -0.1383, 0.0824). Both have a hue of 149.2°, and only the lightness changes.

**fm-c0i, timestamp hover**
- `lib/foreman_web/relative_time.ex:2,10-12`: I moved `SnoozeUI.full_time/1` into the time module as `ForemanWeb.RelativeTime.full/2`. The format string and the default board timezone are the same, so the output does not change. The shared timestamp already uses `RelativeTime.format`, so the hover format now sits next to it.
- `lib/foreman_web/components/ticket_detail.ex:604-610`: the `TicketDetail.timestamp` title is `RelativeTime.full(time)`, for example "Monday, December 7, 2026 at 09:04 CST". The `datetime` attribute is still ISO.
- `lib/foreman_web/components/snooze_ui.ex:16` and `lib/foreman_web/live/sessions_live.ex:1037`: the two old callers now call `RelativeTime.full`.
- **Tests that asserted an ISO title on the shared timestamp: 0.** Every existing test checks only `time[title]` (that it is present), and those still pass. `test/foreman_web/session_state_test.exs:186` asserts ISO on a different element, the state badge's second line, which is outside this ticket (see Open, item 2).

**fm-w7e.7, the Live line**
- `lib/foreman_web/live/session_live.ex:679-684,828`: `#session-live-line` shows `last_activity_at(row)`. This is the newest of `report_at` (the last report), `output_at` (the last screen change stored by the status decision) and `last_seen_at`. With none of them it falls back to `started_at`. Nothing new is written. I kept `last_seen_at` in the max so that the line is never older than before, for example right after a re-register.

## Acceptance evidence

| Ticket line | Evidence |
| --- | --- |
| fm-2a4.11: Done badge text ≥ 4.5:1 in light and dark | Measured headless (`evidence/contrast.cjs`, the computed colour over the composited background, WCAG formula). **Before:** light 4.32:1, dark 9.03:1, on tree and grid (`evidence/contrast-before.log`). **After:** light **4.55:1**, dark **9.03:1** (unchanged), on tree and grid (`evidence/contrast-after.log`). `verify ui` warned "text contrast is 4.32:1" on every tree Done badge at all three widths in light before (`evidence/before/tree-*-light/verify.log`). After, it gives 0 contrast warnings on Sessions at every width and theme (`evidence/after/tree-*/verify.log`, and `evidence/final-code-check.log` on the final code). |
| fm-2a4.11: No other badge changes | `evidence/pixel-diff.log`: base and fix screenshots of Sessions are byte-identical in dark at all widths. In light the only changed box is the Done badge column (for example (976,366)-(1021,468) at 1440, the three Done rows). The class is added only for the Done label (`session_state.ex:277`). Fluxon's success token is not changed, so other success badges stay the same. |
| fm-c0i: hover title is the full human time in the board timezone | `test/foreman_web/components/timestamp_test.exs:20-26` (DateTime, NaiveDateTime and ISO string input all give the title "Monday, December 7, 2026 at 09:04 CST"). Red on the base: `evidence/red.log` (left: `["2026-12-07T15:04:00Z"]`). On the preview: `evidence/titles-after.log`, for example the Waiting card "3 h ago" has `title="Monday, December 7, 2026 at 13:45 CST"`. Walkthrough step 2. |
| fm-c0i: datetime stays ISO | `timestamp_test.exs:24`, and `evidence/titles-after.log` (`datetime="2026-12-07T19:45:40.552179Z"`). |
| fm-w7e.7: the line uses the newest of the last report and the last screen change | `test/foreman_web/live/session_live_test.exs:352` (only a report, 3 min ago: "3 min ago"), `:362` (both: the newer screen change wins). On the preview, the Pi build with a screen change 5 s before the seed, a report 30 min ago and register 45 min ago showed "Live · updated 45 min ago" before and "just now" after (`evidence/sheet-session-*.png`, `evidence/pixel-diff.log`: the only change on the session page is the Live line box). Walkthrough step 4. |
| fm-w7e.7: test with a session that has only screen changes | `session_live_test.exs:344`. The base fails it (`evidence/red.log`, 3 Live line tests red) and the fix passes it (`evidence/green.log`). |

## Screenshots (headless; `verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`)

- Sessions (tree): `evidence/before/tree-<size>-<theme>/01-sessions.png` and `evidence/after/tree-<size>-<theme>/01-sessions.png`.
- Session page (pi-build-live): `evidence/before/session-<size>-<theme>/` and `evidence/after/session-<size>-<theme>/`.
- Grid: `verify ui` takes only one `--local-storage` key, so a theme and the grid view cannot be set together. My first "grid" runs showed the tree, so I moved them to `/private/tmp/ui-polish/discard/`. I took the grid shots with a headless Playwright script instead (`evidence/grid-shots.cjs`): `evidence/after/grid/grid-<size>-<theme>.png`. The grid contrast before and after is in the contrast logs.
- Side by side (before, after, before, after; light then dark): `evidence/sheet-tree-390x844.png`, `sheet-tree-820x1180.png`, `sheet-session-390x844.png`, `sheet-session-820x1180.png`, `sheet-1440-dark.png`, `sheet-grid-small.png`.

`<size>` is 1440x900, 820x1180 and 390x844. All runs had 0 console, page, 4xx/5xx or LiveView errors. I looked at every 1440 image one by one, and at the 820 and 390 images in the sheets.

`ux-critique` (visual lenses) of these shots:
- The badge change cannot be seen at normal viewing: the badge is the same green, the text is a little darker in light, and dark is unchanged. This is the intent: a contrast fix with no visible change in design.
- The Live line now agrees with the tree row of the same session ("output just now"). Before, the row said "output just now" and the page said "updated 45 min ago".
- On the preview, the session page also shows "Status from 45 min ago. The board cannot read this pane now." beside "Live · updated just now". This happens because the preview has no real pane. That note uses `last_seen_at` too (Open, item 3). On a board that can read the pane, the note does not show.
- Contrast warnings on the session page (`#session-state-label` 2.55:1 light and 3.56:1 dark, `#session-state-second` 2.14:1 and 2.94:1) come from the "cannot read this pane" display (`.bb-session-stale`, opacity .55). They are the same before and after and are outside these tickets.

`verify css-tokens . --base 818ad5a --tailwind _build/tailwind-macos-arm64-4.1.12`: clean, 5 tokens, skipped_dynamic 1 (`evidence/css-tokens.log`). Without `--tailwind` it stopped as incomplete, because it looks for the binary in the main checkout.

## Try it

- **URLs:** http://localhost:4850/sessions (Done badges in the tree; click Grid for the cards; hover a Waiting card time), and the pi-build-live page: click its tree row, or http://localhost:4850/sessions/d6e578f3-03fd-4068-b16f-04ba3330a722 (the id changes on every seed; see `/private/tmp/ui-polish/seed-ids.txt`).
- **PIDs, left running:**
  - **61606**: the preview BEAM (`mix run --no-start /private/tmp/ui-polish/try-it-server.exs`, final code), started Mon Dec 7 17:45:40 2026. PID file: `/private/tmp/ui-polish/preview.pid`.
  - **36459**: the `tmux -L ui-polish-scratch` server, started Mon Dec 7 17:26:02 2026. It has one session, `try-it` (`sleep 86400`), and no agent panes.
  - Stopped by PID: 38181 (the base-code preview, started 17:26:16, used for the "before" shots) and 71704 (the first fixed-code preview, started 17:32:22; I restarted it after a rename so that it runs the final code). Both test runs exited by themselves.
- **Database:** `foreman_ui_polish_preview`. Env: `/private/tmp/ui-polish/preview-env.sh` (`FOREMAN_ROLE=web`, `runtime_enabled: false`, `FOREMAN_CONFIG_DIR=/private/tmp/ui-polish/config` with no repos and `os_notifications = false`, both tmux sockets `ui-polish-scratch`, stub `claude`, `pi` and a logging `osascript` first on PATH). The server script refuses to start with any other database or socket, or with a real `osascript`.
- **Seed:** `cd /Users/ryanmessner/dev/foreman-worktrees/ui-polish && . /private/tmp/ui-polish/preview-env.sh && mix run --no-start /private/tmp/ui-polish/seed.exs`. It replaces all sessions in the preview database with 3 Done, 2 Waiting and 1 Pi build (screen change 5 s ago, report 30 min ago, register 45 min ago). "just now" on the Live line holds for one minute after a seed. The preview was seeded at 17:45.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.11/walkthrough.json`, 4 steps: Done badges on Sessions; hover a Waiting time; open the Pi build page; read the Live line. Run its seed right before `record`.
- **Record result:** exit 0, all 4 checks passed (`evidence/walkthrough-record.log`). Three earlier tries failed on my selectors or the recorder: two checks matched more than one element, and the recorder's panel covers the Tree/Grid switch, so it cannot click Grid. I removed the grid step; the grid is covered by the screenshots and the contrast log. Those recordings are in `evidence/failed-try/`.
- **Video:** `evidence/try-it/page@b17e8387269481ec99e5f290f054faf2.webm` (1440x900). Last frame: `evidence/try-it/last-frame.png`.
- **How to stop:**
  ```sh
  ps -p 61606 -o command= && kill 61606     # preview
  tmux -L ui-polish-scratch kill-server      # scratch tmux server (36459)
  ```

## Review against 818ad5a (Standards, then Spec; one after the other, no subagents)

### Standards (AGENTS.md and the standards baseline)
- Fixed, Minor: the helper was named `updated_at/1`, which reads like the Ecto timestamp field. I renamed it to `last_activity_at/1`. I also cut its comment to the ticket reason ("fm-w7e.7: a Pi build sets `last_seen_at` only on register").
- No Critical or Important findings. No state was added, so the state machine rule does not apply. No on-screen copy was added. Times use the shared human format, and this change removes an ISO hover. The CSS has no `@apply` and no `#id` selector. The CSS comment stays, because it explains an override of the vendor (Fluxon) theme value.
- Open, Minor: the badge chooses the class from the label string ("Done"), as the existing Idle check does. If more label-based styles are added, a style field on the view would be better.
- Note (Risk, not asked): each shared timestamp now reads the board timezone, and that is one `board_config` primary-key read (`Foreman.RuntimeState.config/0`). The app already does this read per row (`AgentSessions.label_facts`, `SnoozeUI`). The preview log has 5,960 such reads, and almost all take 0.0 to 0.1 ms. The full suite shows no render that runs outside a process with the database. I left it as is. Caching the board timezone would be a separate change.

### Spec (fm-2a4.11, fm-c0i, fm-w7e.7)
- All six acceptance lines are met (table above). The brief's decisions are followed: the smallest lightness step, the same hue, dark unchanged, two lines in app.css, no new copy, the existing hover format reused (moved, with the same output), no new write, and headless only.
- Not asked for but harmless: a third Live line test (both facts, the newer wins), and `last_seen_at` kept in the max as a lower limit.
- **Open, Important for the coordinator (I did not change this; the brief says to add no write):** `output_at` is the screen-change fact that the status decision stores. But it is written only when the decision's state, signal or rule changes (`lib/foreman/agent_sessions.ex:738-739`), or by a hook (`saw_output`, `:655-668`). `observe_output/3`, which writes on every mark change, has no caller in `lib/` (only a test). So in a long Working stretch with no new report and no state change, `output_at` keeps its time from the start of the stretch, and the Live line can still lag. It lags less than before (start of work or last report, instead of register time). I found this by reading the code; I did not run it against a live Pi build. A full fix would need a write, such as `output_at` on each changed screen at most once per N seconds. That is a decision for a new ticket.

## Open, for new tickets (I did not change these)

1. The Live line can still lag in a long Working stretch with no new report (Spec, above). It needs a decision about writing `output_at` more often.
2. The state badge's second line (`lib/foreman_web/session_state.ex:286`, for example "finished 2 min ago" in the tree) still has an ISO hover (`title={@view.at && DateTime.to_iso8601(@view.at)}`), and `session_state_test.exs:186` asserts it. It is not the shared timestamp, so it is outside fm-c0i. The fix is `RelativeTime.full(@view.at)` and one changed test line.
3. The session page's "cannot read this pane" note says "Status from <time>" with `@row.last_seen_at || state_at || started_at` (`session_live.ex:818-823`). It has the same Pi `last_seen_at` problem as fm-w7e.7, and `last_activity_at/1` could serve it too.
4. `verify ui` takes only one `--local-storage` key, so one run cannot set both a theme and the grid view. This is a tool gap.

## Final gates

- `mix precommit` stops at `foreman.hygiene` with `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit.log`). `tickets/fm-4sj.md` is unchanged from the base (`git diff --quiet 818ad5a -- tickets/fm-4sj.md`). This is the known failure on main.
- I ran the other precommit steps one by one on the final code (`evidence/gates-rest.log`): `compile --warnings-as-errors` exit 0; `format --check-formatted` exit 0; `python3 -B -m unittest discover -s test/scripts` 24 tests OK; session_live and timestamp tests 32 tests, 0 failures.
- Touched suites (all of `test/foreman_web/components`, relative_time, session_state, and every session, snooze, card, needs_you, initiatives, pull_requests, request and waiting LiveView test): 418 tests, 0 failures (`evidence/touched.log`).
- Full `mix test --max-cases 4` on the final code (`evidence/final-tests.log`): 2678 tests, 27 failures. The base had 2673 tests and 27 failures (`evidence/base-tests.log`); the 5 extra tests are the new ones. `comm -13` and `comm -23` of `base-fail.txt` and `final-fail.txt` are both empty, and `comm -13 main-fail.txt final-fail.txt` (main's list from `/private/tmp/main-health/a.txt`) is empty too (`evidence/comm.txt`). So exactly the same 27 tests fail, and the base list equals main's. No flaky suite needed a separate re-run.
