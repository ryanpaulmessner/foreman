# fm-2a4.8 build report: Done strip card cuts the finish time at phone width

Worktree `/Users/ryanmessner/dev/foreman-worktrees/done-strip`, branch `fix/done-strip-phone`, base `54c69ffef6d52b30321f33358bfa40edd43aef89`. All changes are uncommitted. I made no commits, pushes, merges or ticket edits. I did not touch the live board, `foreman_dev` or Ryan's tmux servers. No real macOS notification was sent. Evidence paths are relative to this report's folder.

## Cause

At 390 the Tree/Grid switch floats right. The Done grid sat beside it, so it was only about 265 px wide. Its two columns made each card 128 px wide. After the card's padding and the 44 px kept for the Peek button, each line had 68 px. Both lines had `truncate`, so "finished 2 min ago" became "finished 2…". Names longer than about 10 characters were cut in the same way (`evidence/clip-before-five.log`: all 10 lines cut at 390).

## What changed (3 files, +11 −2; `evidence/diff.patch`)

- `assets/css/app.css:140-144`: one rule set at `max-width: 600px` only:
  - `.bb-session-done-list { clear: both; }`: the Done cards start below the view switch and use the full width (171 px cards, 111 px per line).
  - `.bb-session-done > span { white-space: normal; overflow-wrap: anywhere; }`: a card's name and finish time wrap to more lines and are never cut.
- `lib/foreman_web/live/sessions_live.ex:999-1003`: the Done grid gets the class `bb-session-done-list`. There is no new element and no copy change. The Waiting strip does not change.
- `test/foreman_web/live/session_done_live_test.exs:78`: the Done card is asserted inside `#done-sessions.bb-session-done-list`, in Tree and Grid. This failed on the old markup, with 2 failures (`evidence/red.log`).

Desktop and tablet are not affected: the rules apply at 600 px and below only.

## Acceptance evidence

| Ticket line | Evidence |
| --- | --- |
| At 390x844 the card shows the full finish time (wrap or a second line), light and dark | `evidence/clip-after-one.log` and `evidence/clip-after-five.log`: a headless probe (`evidence/clip-probe.cjs`) checks every Done card line for cut text (scrollWidth/scrollHeight greater than the box) and for overlap with the view switch. Result: "PASS: no cut text and no overlap at 390", for light and dark. "finished 2 min ago" is full at 111 px. The same probe on the base fails (`evidence/clip-before-one.log`: `CUT "finished 2 min ago" (68px)`; `clip-before-five.log`: 10 cut lines). Screenshots: `evidence/after-one-390x844-review.png`, `evidence/after-five-390x844-review.png`, `evidence/phone-390-frames.png`. |
| `verify ui` of Sessions with one Done session at 1440, 820 and 390 | `evidence/after-one-<size>-<theme>/` for 1440x900, 820x1180 and 390x844, in light and dark. All 6 runs are clean (0 console, page, 4xx/5xx or LiveView errors). `summary.md` and `result.json` are in each folder. |

## Screenshots (all taken with `verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>`, headless)

Each pattern below has six folders: `1440x900`, `820x1180` and `390x844`, each in `light` and `dark`. `<state>-<size>-review.png` puts light and dark side by side.

| State | Before (base) | After |
| --- | --- | --- |
| One card, "finished 2 min ago" (3 min in the base shot) | `evidence/before-one-<size>-<theme>/` | `evidence/after-one-<size>-<theme>/` |
| Five cards: just now, 2 min ago, 3 h ago, 12 d ago (the longest age; the app has no date format), a 71-character name, and a long project and ticket | `evidence/before-five-<size>-<theme>/` | `evidence/after-five-<size>-<theme>/` |

All 24 runs are clean. The only warning is the same text-contrast warning on the tree "Done" badge, before and after. It comes from older code and is not in the strip. I looked at each 390 sheet one by one. I looked at the 1440 and 820 sheets in `evidence/wide-contact-sheet.png`.

**Desktop and tablet are the same as the base, pixel for pixel.** I reseeded, took 1440 and 820 in both themes on the final code and then on the base code (the base was restored with `git checkout`, then the patch was applied again), and compared the images. All 8 pairs are identical (`evidence/px-compare.txt`, folders `evidence/px-before-*` and `evidence/px-after-*`).

`ux-critique` (visual lenses) on the 390 shots:
- The cards now line up below the Tree/Grid switch. "Done 5" stays on the line of the switch.
- In a row of two cards, the shorter card stretches to the height of the taller one (e.g. "build-just-now" beside the 4-line long name). This is how the strip grid already works, and the Waiting strip does the same. I left it.
- The 71-character name takes 4 lines. This is the worst case and it is readable.

`verify css-tokens . --base 54c69ff --tailwind _build/tailwind-macos-arm64-4.1.12`: clean, 2 tokens, 0 dynamic skipped (`evidence/css-tokens.log`).

## Try it

- **URL:** http://localhost:4836/sessions at a phone width (390x844), in light and dark. The Done strip shows five cards with full finish times.
- **PIDs, left running:**
  - **92606**: the preview BEAM (`mix run --no-start /private/tmp/done-strip/try-it-server.exs`, final code), started Mon Dec 7 10:52:23 2026. PID file: `/private/tmp/done-strip/preview.pid`.
  - **36995**: the `tmux -L done-strip-scratch` server, started Mon Dec 7 10:40:45 2026. It has one session, `try-it` (`sleep 86400`), and no agent panes.
  - Stopped by PID: the earlier previews 37185 (10:40:45), 60290 (10:45:05), 68027 (base, 10:47:19), 72061 (10:48:27) and 88682 (base, 10:51:44).
- **Database:** `foreman_done_strip_preview`. Env: `/private/tmp/done-strip/preview-env.sh`: `FOREMAN_ROLE=web`, `runtime_enabled: false`, `FOREMAN_CONFIG_DIR=/private/tmp/done-strip/config`, both tmux sockets `done-strip-scratch`. Stub `claude`, `pi` and a logging `osascript` (it writes to `/private/tmp/done-strip/osascript.log`; it was never called) are first on PATH. The server script refuses to start with any other database, socket or a real `osascript`.
- **Seed:** `cd /Users/ryanmessner/dev/foreman-worktrees/done-strip && . /private/tmp/done-strip/preview-env.sh && mix run --no-start /private/tmp/done-strip/seed.exs five` (or `one` for the single card). It replaces all sessions in the preview database. The "2 min ago" card shows "2 min" only for one minute after a seed.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-2a4.8/walkthrough.json`, 3 steps: open Sessions; the card shows "finished 2 min ago" in full; the long name card is there. Run its seed right before `record`.
- **Record result:** exit 0, all 3 checks passed (`evidence/walkthrough-record.log`). The first three tries failed (`evidence/try-it/`, `try-it-2/`, `try-it-3/`): a check matched five cards, and two text selectors did not match. I fixed the selectors.
- **Video:** `evidence/try-it-4/page@3cb490335b4d3ff1642865a642409c19.webm` (1440x900). The recorder has a fixed 1440x900 window and no viewport option, so it cannot show the phone width. The phone view is in a separate headless 390x844 recording (`evidence/phone-video.cjs`): `evidence/phone-390/light/page@d44bbf90b31aa3c5e72b428d8f3dfb1d.webm` and `evidence/phone-390/dark/page@9a0792fe8309edf5cf4984fda09cc51f.webm`, frames in `evidence/phone-390-frames.png`. "finished 2 min ago" is visible in both themes (`evidence/phone-video.log`).
- **How to stop:**
  ```sh
  kill 92606   # preview; check first: ps -p 92606 -o command=
  kill 36995   # done-strip-scratch tmux server
  ```

## Review against 54c69ff (Standards, then Spec; run one after the other, no subagents)

### Standards
- No Critical or Important findings. There is no state, so the state machine rule does not apply. The CSS uses no `#id` selectors and no `@apply`. The new class follows the `bb-session-*` names.
- Fixed, Minor: the CSS comment only said what the rule does. It now says why (the view switch floats), which is not clear from the code.
- Open, Minor: the phone rule overrides the Tailwind `truncate` class in the markup from `app.css`. This works because unlayered `app.css` rules win over the utilities layer. Tailwind `max-[600px]:` classes in the markup would do the same, but the session layout already keeps its 600 px rules in `app.css`, so I followed that.
- Open, Minor: the new test assertion checks for a class, not a visible result. The brief asked for an assertion on changed markup. The visible result is proved by `clip-probe.cjs`.

### Spec (fm-2a4.8)
- Both acceptance lines are met (table above). The fix is the smallest one that shows the full text: no new copy, no shorter time format, no tooltip. Desktop and tablet are the same as the base, pixel for pixel.
- Other cuts or overlaps in the Done card at 390: long names were cut, and now wrap. No overlap, before or after (the probe checks the view switch). The Done card does not show project or ticket text, so there was nothing to fix there.
- Not asked for, but needed: the `clear: both` moves the Done cards on a phone about 22 px down, below the switch. Without it each line has 68 px, and "finished 2 min ago" would take 2 to 3 lines.

## Open, for new tickets (I did not change these: the brief says to change nothing else)

1. **The Waiting strip has the same cut at phone width.** Its cards use the same `bb-session-wait` layout with `truncate`, so "Waiting on you" and "name · time" are cut the same way. The fix would be the same phone rule for `#waiting-sessions`.
2. **The Done card's hover title is a raw ISO time** (`sessions_live.ex:1026`, `title={DateTime.to_iso8601(item.row.finished_at)}`). The house rule asks for the shared human format with the full time on hover, never an ISO string.
3. **Long names are still cut at 1440 and 820** in the Done card, with no hover title for the full name. The brief asked for these widths to stay the same as the base.
4. On the tree rows at 390 (outside the strip), the long name and the long ticket id are cut with "…". This is older code.

## Final gates

- `mix precommit` stops at `foreman.hygiene`: `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit.log`). The file is `tickets/fm-4sj.md`, which is the same as in the base (`git diff --quiet 54c69ff -- tickets/fm-4sj.md`). fm-jsa.6's base hygiene log shows the same file. This is a base failure, not mine.
- The remaining precommit steps, run one by one (`evidence/gates-rest.log`): `compile --warnings-as-errors` exit 0; `format --check-formatted` exit 0; `python3 -B -m unittest discover -s test/scripts` 24 tests OK.
- Touched suites: session_done, session_snooze, next_key, restart_banner, initiatives and sessions LiveView tests: 103 tests, 0 failures (`evidence/touched.log`).
- Full `mix test --max-cases 4` (`evidence/final-tests.log`): 2639 tests, 27 failures. The base has 28 (`evidence/base-tests.log`). `comm -13 base-fail.txt final-fail.txt` is empty, so there are no new failures. The one that only failed in the base is `CLITransportTest` "built escript uses PG settings…", which is on the brief's list of tests that can flake. `comm -13` against `/private/tmp/main-health/a.txt` is also empty.
