# fm-df9.5 build report: Done in the n key, the picker and the peek

Worktree `/Users/ryanmessner/dev/foreman-worktrees/picker-done`, branch `feat/picker-done`, base `34cc8a5a20434b24152d9e7283a473ebd675aac9`. Nothing is committed or pushed. Evidence paths are relative to this report's folder.

## What changed

- **`n` order** (`lib/foreman/next_target.ex`, new, pure). `next(cards, sessions, current)` returns `{:card, id}`, `{:session, id}` or nil.
  - The order is the pending cards, then the Done sessions, then the first card again.
  - `sessions` is every session in the Sessions page order as `{id, done?}`. So when a session's Done mark has cleared after its peek, `n` still goes on from its place.
  - "What is open now" comes from the address: the open card on Needs you, or the peek on Sessions.
- **`n` handler** (`lib/foreman_web/keys.ex:11-34`):
  - On the Sessions page, `n` opens the peek in place and keeps the page's other address values. From any other page, it goes to `/sessions?peek=<id>`.
  - Cards now use Needs you's own order (`NeedsYouLive.grouped/1`). The old handler used `Requests.pending_visible/0`, which differs when one ticket's cards are not next to each other. The test fails on the old order (`evidence/grouped-order-red.log`).
- **Sessions page order** (`lib/foreman_web/live/sessions_live.ex:443-470` (`page_order/0` at :444)): new `page_order/0` gives the tree's order with a Done flag, the same rows and order as the Done strip. `refresh/1` now uses the same `entries/1` helper; its behaviour is unchanged.
- **Panels** (`lib/foreman_web/panels.ex:46-47`): `peek/2` is public: it is the same step a Peek button sends.
- **Picker** (`lib/foreman/picker.ex:18-41`): `statuses/0` gains `d` / Done between `w` and `k`, and the group order is Waiting, Done, Working, Idle. `status("Done")` is now `:done`, so a Done session leaves the Idle group and the `i` chip. `picker_live.ex` adds the group name "Done" and the empty text "No session is done.".
- **Keys list** (`lib/foreman/keys.ex:21,37-49` (`picker_filters/0` at :41), `lib/foreman_web/panels.ex:180-192`):
  - The `n` row reads "Next card, then Done sessions".
  - A new part, "In the go-to picker", lists `w`, `d`, `k`, `i` then Space ("Only Done sessions", and so on). The rows come from `Foreman.Picker.statuses/0`, which is also where the picker's box reads its chip keys (`data-chips`), so the two cannot differ.
- **Picker box** (`assets/js/picker.js:11-14,44-48`): a chip key then Space, typed in the moment after `/` and before the box joins, now sets the chip. Before, it went into the box as text. The browser check found this: `evidence/early-chip-red.log` fails at group 9 without the fix.
- **Peek seen rule:** no code change. fm-2a4.4 already runs the session page's dwell (`ForemanWeb.SessionSeen`, machine `SessionSeenDwell`) in `PeekLive`. This ticket reuses it as it is and adds tests and browser checks for the `n` path.
- No machine changed, so `docs/machines/` is unchanged.

## Acceptance evidence

| Acceptance | Evidence |
|---|---|
| `n` with no cards and one Done session opens that session's peek on the Sessions page; with one card and one Done session it goes card, session, card | Pure: `test/foreman/next_target_test.exs:30`, `:34`; several of each `:39`; wraps `:71`, `:77`. LiveView: `test/foreman_web/live/next_key_live_test.exs:48` (from another page it redirects to `/sessions?peek=`; on Sessions the peek opens in place), `:63` (card, session, card), `:80` (Sessions page order; a seen session still marks the place), `:110` (Needs you card order). Browser: `evidence/browser.log` group 4 (card, card, then picker, release, finished-build in the page order, each with the peek open, then the first card) and group 10. |
| The picker lists Done sessions in their group, and `d` then Space shows only them, with a chip | Pure: `test/foreman/picker_test.exs:35`, `:102`, `:113`, `:123`. LiveView: `test/foreman_web/live/picker_live_test.exs:381` (group between Waiting on you and Working; not in Idle; the `i` chip leaves it out), `:403` (`d` with `box: true`, chip on, `data-chips='wdki'`), `:420` (no Done session). Browser: groups 1, 2 and 9 (real `d` and Space keys, Backspace, clicks). |
| A Done session shown in a peek for 2 s in a focused tab becomes Idle; in a background tab it stays Done | LiveView: `test/foreman_web/live/peek_live_test.exs:40`, `:55` (from fm-2a4.4, unchanged); `next_key_live_test.exs:124` (the peek that `n` opens clears Done after at least 2,000 ms and the Done strip goes), `:140` (no focused report: still Done after 2.2 s). Browser, headed Chromium with real window focus: group 5 (still Done at 1 s; the row behind the peek turned Idle 2,323 ms after it opened; Done 3 to 2; the peek badge reads Idle), group 6 (closed with Esc at 1.2 s: stays Done), group 7 (another window in front, `focused: false`, 2.6 s: stays Done; back to front: clears), group 8 (the tab reports `hidden`: stays Done). |
| The `?` list and the picker's chips show the `d` filter | `test/foreman_web/live/keys_live_test.exs:138` (every chip in the picker's `data-chips` has a row in Keys), `:165` (`n` row), `test/foreman/keys_test.exs:38`. Drift proofs: when the filter rows leave out `d`, both tests fail (`evidence/keys-drift-mutation.log`). When the `n` binding is hidden from the list, the existing binding drift test still fails (`evidence/bindings-drift-mutation.log`). Browser group 3. |

TDD record: `evidence/red.log` was taken with no implementation in place (the draft `next_target.ex` moved aside): 21 of 55 tests failed, all of them new or changed tests. Also red first: `evidence/keys-red.log` and `evidence/grouped-order-red.log`. Green: `evidence/green.log` and `evidence/focused.log`.

## Screenshots

Taken with `verify ui --viewport <w>x<h> --local-storage phx:theme=<light|dark>` at 1440x900, 820x1180 and 390x844, in light and dark: 7 states, 42 runs, all clean (no console, page, network or LiveView errors). The only warnings are contrast warnings at about 4.3:1 on the existing Done badge and muted text from fm-2a4.4. The states were set up with real key presses (`evidence/verify-setup.cjs`, `evidence/screens.sh`). Folders are `evidence/screens/<state>-<size>-<theme>/`; each state also has a contact sheet `evidence/<state>-contact.png`.

| State | Folder prefix | What I saw |
|---|---|---|
| Picker, empty box | `screens/empty-` | Groups in order: Waiting on you, Done (finished-build, picker, release with green badges), Working, Idle. The chips read Waiting w, Done d, Working k, Idle i, and fit on one line at 390. |
| `d` chip on | `screens/chip-d-` | Done chip filled with a check in both themes; only the three Done rows. |
| `d` chip, no Done session | `screens/chip-d-none-` | "No session is done." and "Remove the Done filter". |
| `?` list | `screens/keys-` | "Next card, then Done sessions" and the "In the go-to picker" part with "d then Space: Only Done sessions". It fits at 1440x900; at 390 the panel scrolls (its existing `max-height` and `overflow-y`). |
| Peek of a Done session, before 2 s | `screens/peek-before-` | Done badge and "finished 5 min ago" in the header. The setup reports no window focus, so the mark stays for the shot. |
| The same peek after 2 s | `screens/peek-after-` | Idle badge. Behind the peek the Done strip shows Done 2 (`evidence/peek-before-after-1440-left.png` puts the left half of both 1440 shots side by side: Done 3, then Done 2). |
| `n` at the last card | `screens/n-last-` | From `/needs-you?card=<second card>`, `n` lands on Sessions with picker's peek open (the first Done session in page order). |

At 1440 the peek covers the right half of the page, so a tree row's own badge is under it. The Done strip count on the left shows the change.

## Browser checks

`evidence/browser.cjs` uses real key presses and headed Chromium with focus emulation off, the fm-2a4.3 method, so `document.hasFocus()` is the real window focus. It passes 12 of 12 groups with no console errors (`evidence/browser.log`).

- Group 8 (hidden tab): headed Chromium on macOS does not hide a window it cannot occlude. So the script sets `document.visibilityState` to `hidden` and sends `visibilitychange`, as the browser would. This proves the board's side of the rule, not the browser's.
- The LiveView test `peek_live_test.exs:40` covers visible but unfocused and hidden but focused.

I did not rerun the fm-df9.4 picker script or the fm-df9.3 keys script. Their fixtures belong to other previews, and fm-df9.4's group 3 expects the old Idle-with-Done grouping that this ticket changes. Their LiveView suites pass (see the gate).

## Review

The three axes ran one after another, without subagents. Notes: `evidence/review.md`.

- **Standards:**
  - Minor, fixed: a comment in `keys.ex` repeated the `NextTarget` doc.
  - Minor, fixed: a long comment line in `picker_live.ex`.
  - Minor, fixed: the early-chip code needed a comment to explain it. It is now a named method.
  - Minor, left: `ForemanWeb.Keys` asks `SessionsLive` and `NeedsYouLive` for their orders.
  - Minor, left: a 2.2 s `refute_receive` wait in one test, the same pattern as the peek tests.
  - No state is kept outside a machine.
- **Spec:**
  - All four acceptance lines are built.
  - Fixed on the way: `n` used a different card order from Needs you.
  - Decision recorded: on Sessions with a peek open, `n` goes on to the next Done session after that session's place, even if the peeked session is not Done.
  - Two small additions: the early chip, and the `n` row's text.
- **Risk:**
  - Safety fact (level 4): the seen time is written only by the existing dwell. This diff does not touch it (`git diff 34cc8a5 -- lib | grep -c mark_seen` gives 0), and the tests and browser groups 5 to 8 show the 2 s rule holds through `n`.
  - Confirmed and accepted: each `n` press runs one Sessions page refresh's worth of queries.
  - Confirmed and accepted: `n` with the Keys list open on Sessions now opens a peek and closes Keys. That is the panel machine's own `peek` rule.
  - Cleared: the `refresh/1` refactor, the card-only cycle, the Keys rows binding no key, and a quick run of `n` marking nothing seen.

No Critical or Important finding is open.

## Try it

- **URL:** http://localhost:4831/sessions (HTTP 200)
- **Preview processes**, all started 2026-12-04:

  | PID | Process | Started |
  |---|---|---|
  | 55851 | `sh -c 'tail -f /dev/null \| mix phx.server'` wrapper | 14:40:34 |
  | 55852 | `tail` (keeps the watchers' stdin open) | 14:40:34 |
  | 55853 | BEAM | 14:40:34 |
  | 56341 | tailwind | 14:40:36 |
  | 56468 | esbuild | 14:40:37 |

  Log: `/private/tmp/picker-done/preview/server.log`, with no `[error]` lines.
- **Scratch tmux:** server **52298** (`-L picker-done-scratch`, started 14:40:11), with pane `%0` running shell **52456**, which prints a line every second. The preview uses it for both sockets.
- **Environment:** `/private/tmp/picker-done/preview/env`. Database `foreman_picker_done_preview`, `PREVIEW=1`, `FOREMAN_ROLE=web`, `PORT=4831`, config dir `/private/tmp/picker-done/preview/config`, stub `claude` and `pi` first on PATH.
- **Seed:** `. /private/tmp/picker-done/preview/env && cd /Users/ryanmessner/dev/foreman-worktrees/picker-done && mix run /private/tmp/picker-done/preview/seed.exs`. It refuses any other database.
  - It truncates the preview's sessions and cards, then creates 10 live sessions and one ended session.
  - Waiting on you: release-build and keys.
  - Done: release, finished-build and picker. The Sessions order is picker, release, finished-build.
  - The rest are Working or Idle.
  - It also creates 2 pending cards. The ids are in `/private/tmp/picker-done/preview/fixtures.json`.
  - Right now all three Done sessions are Done.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.5/walkthrough.json`, 7 steps. The recorder cannot press keys, so it clicks Peek buttons, and each step names the keys to press in play mode (`n`, `/`, `d` then Space, Backspace, `?`).
  - `check`: valid, 7 steps.
  - `record`: exit 0 (`evidence/walkthrough-record.log`).
  - Two earlier recordings failed. `evidence/walkthrough/` had a quoted selector. `evidence/walkthrough-2/`: the narration panel covered the peek's Close button, so that step now uses `goto`. I kept both folders.
- **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.5/evidence/walkthrough-3/page@3e36d2f3ebea72053b46402e43fc3b50.webm`. I looked at its frames in `evidence/walkthrough-3/contact.png`: the Done strip shows 3, picker's peek opens with Done and then reads Idle, and the strip shows Done 2. One frame shows the board's "Not connected… Trying again" line while a page loads after `goto`. The step passed, and the server log has no error.

To stop the preview, first confirm the PIDs, then stop them by PID:

```sh
ps -p 55851,55852,55853,56341,56468,52298,52456 -o pid=,lstart=,command=
kill -TERM 55853 55852 55851; tmux -L picker-done-scratch kill-server
```

## Open

- **Ryan to confirm:** `n` from a peek of a session that is not Done, on Sessions, goes to the next Done session below it, not to the first card. The spec is silent on this.
- **Not checked:** Ryan's own five card answers with peek and `n` (the epic's outside check).
- **Possible follow-up, not filed:** the walkthrough recorder has no key-press action. This is the third ticket in this epic to hit it.
- **Possible follow-up, not filed:** the Done badge text is about 4.3:1 contrast (verify warning, from fm-2a4.4).

## Final gate

```text
Base full suite (34cc8a5, before changes)  5 properties, 2488 tests, 27 failures   evidence/base-test.log, base-failures.txt
Final full suite (final tree)              5 properties, 2509 tests, 27 failures   evidence/final-tests-2.log, final-failures-2.txt
comm -3 base final                         empty (evidence/failure-delta-2.txt)
Earlier full run (before the last edits)   2509 tests, 28 failures: the extra one was LockedReplyTest
                                           (DB owner exited while another worktree's suite ran);
                                           alone 3 times: 2 tests, 0 failures (evidence/locked-reply-retry.log)
Touched and neighbour suites               190 tests, 0 failures (evidence/focused.log)
compile --warnings-as-errors (test env)    exit 0 (evidence/gate-compile.log)
foreman.hygiene                            %{operator_path: 1}: tickets/fm-4sj.md, which the base has too;
                                           no changed or new file matches (evidence/hygiene-compare.log)
format --check-formatted                   exit 0
python3 -m unittest (test/scripts)         OK (evidence/gate-python.log)
git diff --check                           clean
browser.cjs                                12 PASS, 0 FAIL (evidence/browser.log)
verify ui                                  42 runs clean (7 states x 3 widths x 2 themes)
walkthrough check / record                 valid, 7 steps / exit 0
```

`mix precommit` stops at `foreman.hygiene` with the same single `operator_path` finding as the base (`evidence/final-precommit.log`). I ran each step after it on its own, as shown above.

Mix ran only in this worktree, with `MIX_TEST_PARTITION=picker`, `TMPDIR=/private/tmp/picker/` and the shims removed from PATH. OTP is 29, and there is no `.tool-versions` file.
