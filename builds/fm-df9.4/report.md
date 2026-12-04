# fm-df9.4: go-to picker

Built on `feat/picker` in `/Users/ryanmessner/dev/foreman-worktrees/picker`, uncommitted, base `c2a6d037565969cd177c2fdf115f4bdcd340075d`. No commits, pushes, ticket edits, board restarts or `foreman_dev` access. Paths under `evidence/` are relative to this report's folder.

## What changed

- **Key table** (`lib/foreman/keys.ex:29-31`): `/`, Cmd+K and Ctrl+K open the picker. Each binding now has a `mod` field (nil, `"Meta"` or `"Control"`). The `?` list shows three rows, `/`, `Cmd+K` and `Ctrl+K`, each with "Open the go-to picker".
- **Panel machine** (`lib/foreman/panels.ex:26-33`): new states `picker_open` (s3) and `picker_over_peek` (s5) and a new `picker` event. Esc, Close and a click outside return to what was open before the picker. Enter on a row is `navigate`, which leads to the page only. Shift+Enter is `peek`, which leads to peek open. While the picker is open, `picker` and `keys` are ignored. `docs/machines/panels.md` is regenerated.
- **Match and ranking** (`lib/foreman/picker.ex`, new, pure):
  - Matching: the typed letters must appear in the same order (case and spaces ignored). A letter scores more at a word start or right after the previous matched letter, and a gap costs a little. A name field (a session's name, a card's question, a page's name) gets +3 over the ticket, branch and coordinator fields.
  - Ranking: best score first; equal scores keep the list order.
  - `arrange/1` puts Waiting, Working and Idle sessions first (by name within each group), then cards, then pages.
  - `statuses/0` lists the `w`/`k`/`i` chips. The later `d` chip and Done group each add one entry.
  - An idle build whose ticket is in review ("In review") goes in the Idle group.
- **Picker LiveView** (`lib/foreman_web/live/picker_live.ex`, new): one child process per open picker, mounted by `ForemanWeb.Panels`, so a page needs no picker code.
  - It reads the list on mount, on every board event (`Foreman.Events`), and every 3 s while open, the same cadence as `RequestCount`.
  - Each list refresh keeps the selected row.
  - Enter and Shift+Enter send `{ForemanWeb.Panels, :go | :peek, …}` to the page. Its Panels hook (`lib/foreman_web/panels.ex:38-44`) steps the machine and goes there. On Needs you, a card opens in place and the `peek=` value is dropped.
  - Card rows use `NeedsYouLive.grouped(Requests.pending_visible())`, the same order as Needs you and the drawer.
  - On a session's own page, that session's row has no Peek button.
- **Page script**:
  - `assets/js/picker.js` (new): the box's keys. Up/Down/Ctrl+N/Ctrl+P move; Enter opens; Shift+Enter peeks; `w`/`k`/`i` then Space sets a chip; Backspace on an empty box removes it. A list hook keeps the selected row in view.
  - `assets/js/keys.js`:
    - Cmd+K and Ctrl+K act only when no text box has focus.
    - While the picker is on top, only Esc acts.
    - Keys typed in the ~20 ms before the box joins are kept and put into the box (`evidence/open-gap.log`).
  - `assets/js/panels.js`: the picker joins the focus stack; focus goes to the box, and Tab wraps inside the picker.
- **Small shared changes**:
  - `RequestDrawer.question/1` is public.
  - `ForemanWeb.Keys.open/3` is public and gains a `close_peek` option.
  - `NeedsYouLive.open_from_drawer/3` gains the same option.
  - `app.css` has the picker rules, among them the chip "on" style: filled primary with a check.
- **Fixed on the way (base bug):** Answers and Previews crashed on every board event because they had no clause for `{:notification, :foreman_events, _}`. That crash closed an open picker or peek on those pages. Each page now has a no-op clause (`answers_live.ex:99`, `previews_live.ex:12`). The test failed first (`evidence/event-crash-red.log`) and passes now (`evidence/event-crash-green.log`).

### Cmd+K / Ctrl+K in a text box: the board does nothing

The ticket says Cmd+K or Ctrl+K "opens it from anywhere". The spec, decision 2, says: "Keys act only when no text box, select or editable area has focus", and "Esc is the one key that also works from inside a text box". The epic also puts "any key that acts while a text box has focus" behind ask-first. I built it the spec's way: in a text box (the picker's own box included), Cmd+K and Ctrl+K do nothing on the board, and the browser keeps its default. Outside a text box they open the picker, also over a peek. If Ryan wants them to work in text boxes too, that is a one-line change in `keys.js`, but it needs his OK first.

## Acceptance evidence

| Acceptance | Evidence |
|---|---|
| `/` opens the picker with focus in its box; in a text box `/` types a slash; Cmd+K or Ctrl+K opens it (see the text box decision above) | Browser `evidence/browser.log:1` (focus in box), `:14` (`/` types a slash in a text box; the chords do nothing there), `:15` (both chords from the page and over a peek). Every page: `test/foreman_web/live/picker_live_test.exs:374`. |
| Three letters of a session name put that session on top with the letters marked; Enter opens its page; Shift+Enter opens its peek | Pure: `test/foreman/picker_test.exs:53`. LiveView: `picker_live_test.exs:118`, `:208`, `:236`. Browser: `browser.log:1` (`rbu` gives release-build, `r` and `bu` marked), `:9`, `:10`, `:18` (`/release-d` typed with no delay). |
| `w` then Space shows only sessions that wait on Ryan, with a chip; Backspace removes it; the same for `k` and `i` | `picker_live_test.exs:149`, `:133`, `:180`; pure `picker_test.exs:100`; browser `browser.log:3-6` (real keys, mouse chips, Remove button). |
| Esc with the picker over a peek closes only the picker; a second Esc closes the peek; Enter on a row closes both and goes there | Machine `test/foreman/panels_test.exs:35`, `:42`; LiveView `picker_live_test.exs:276` (same peek process kept), `:294`, `:304` (Needs you, card over a peek); browser `browser.log:11-12`. |
| A session that starts to wait while the picker is open moves to the Waiting group without a reload | `picker_live_test.exs:339`, `:363` (a new card; the selection stays). Browser `browser.log:17`: the state changed through Postgres from another process; the row moved in about 2.7 s, with no reload. |
| Each UI state has a LiveView test | Empty box `picker_live_test.exs:83`; results `:118`; no results, with and without a chip `:133`; chip with no sessions `:180`; no sessions and no cards (pages only) `:189`. |
| Focus stays inside while open and goes back when it closes | `browser.log:8` (40 Tab and 10 Shift+Tab presses stay inside; Esc and a click outside return focus to the opener button), `:11` (Esc over a peek returns focus into the peek). |
| The `?` list shows `/` | `test/foreman_web/live/keys_live_test.exs:121`; drift test `:105` now also checks `data-mod`. Mutation proof: hiding the chord rows from the list fails both tests (`evidence/table-drift-mutation.log`; reverted). Table test `test/foreman/keys_test.exs:4`. Browser `browser.log:16`. |
| `verify ui` of the picker (empty box, results, no results, chip on) at 1440 and 820, light and dark | See Screenshots: 42 pages in total, all clean. |

The brief also asked for these:
- Enter, Shift+Enter and the row's Peek button: `picker_live_test.exs:256` (Peek button), `:247` (Shift+Enter on a card or a page does nothing), `:269` (no Peek button on the session's own page). Browser `:12`: the Peek button works with Enter, Space and a click.
- `j n g ?` typed in the box are letters: `browser.log:2`.
- `w` then Space, and Backspace: `:3-5`.
- Up, Down, Ctrl+N and Ctrl+P: `:7`.
- While the picker is open, `?` does not open the Keys list: `picker_live_test.exs:322`.

## Screenshots

I looked at every image, using the contact sheets and full-size crops for detail.

- Picker states: `/sessions#empty`, `#results` ("rel"), `#none` ("zzqx"), `#chip` (w then Space), `#chip-none` (chip with "zzqx": "Nothing matches" and the Remove button), and the picker over a peek. Each state was taken at 1440x900, 820x1180 and 390x844, light and dark, with real key presses before the capture (`evidence/verify-setup.cjs`, `evidence/screens.sh`). Folders: `evidence/screens-<size>-<theme>/`, contact sheets: `evidence/screens-<size>-<theme>-contact.png`. All 36 pages are clean: no console, page, network or LiveView errors. The only warnings are the existing muted-text contrast warnings.
- No sessions and no cards (pages only): `evidence/pages-only-<size>-<theme>/01-sessions_empty.png`, all 6 clean; contact sheet `evidence/pages-only-contact.png`.

What I saw:
- The picker is centred 12% from the top and dims the page.
- The Waiting chip that is on is filled in the primary colour with a check: black in light, white in dark.
- Marked letters are bold on a tint and readable in both themes.
- At 820 the panel fits.
- At 390 the chips wrap under the box, and the badges size to their text after a fix in this round. Phone width is a non-goal.
- Over a peek, the picker sits on top and the peek is dimmed and inert.

## Browser checks

- `evidence/browser.cjs` runs real key presses against the preview and passes all 19 groups (`evidence/browser.log`).
- fm-df9.3's browser script, unchanged except for its URL and fixture file, also passes all 13 groups on this branch (`evidence/keys-regression.cjs`, `evidence/keys-regression.log`). So the existing keys still work: the highlight, Enter and Space, `n`, the `g` keys, Ctrl/Alt/Cmd, the document panel, the drawer and the ticket sheet.

TDD record: each test first failed for the expected reason.
- `evidence/machine-red.log`, then `machine-green.log` (key table and machine).
- `picker-red.log`, then `picker-green.log` (match and rank).
- `picker-live-red.log` (18 of 19 failed before the LiveView existed).
- `event-crash-red.log`, then `event-crash-green.log`.

## Review

I ran the three axes one after another, without subagents. Notes: `evidence/review-standards.md`, `review-spec.md`, `review-risk.md`.

- **Standards:**
  - Important, fixed: the picker's chip filter assign was named `status`, which reads like an ad hoc status field. It is now `chip`. The picker's lifecycle is the declared `Foreman.Panels` machine.
  - Minor, fixed: a narrating comment in `keys.js`.
  - Minor, left: the picker's page list repeats the nav's names, paths and icons.
  - Minor, left: two comments that explain LiveView behaviour.
- **Spec:**
  - Recorded: the Cmd+K text box decision above.
  - Recorded: "In review" sessions are in the Idle group.
  - Addition: a chip with an empty box and no sessions in that status says "No session is waiting on you." (or working, or idle).
  - Addition: the Answers and Previews event fix.
  - Fixed during review: keys typed right after `/` could act on the page (`n`, `g`, `j`). They now go into the box.
  - Nothing from the Done group or the `d` chip is built.
- **Risk** (code every page loads):
  - Safety fact: every existing key and panel behaves as before. Proof: the fm-df9.3 browser script passes 13 of 13, the focused suites pass 229 tests, and the full suite has the base's 27 failures only.
  - Confirmed risk, fixed: on Needs you, Enter on a card over a peek kept `peek=` in the address, so the peek reopened. Test `picker_live_test.exs:304`.
  - Confirmed risk, fixed: the Answers and Previews event crash.
  - Confirmed, by design: on board pages, outside a text box, Cmd+K and Ctrl+K no longer reach the browser (Chrome and Firefox use Ctrl+K for search on Linux and Windows).
  - Implementation note, fixed: a hook on the box itself left `aria-activedescendant` stale after fast arrow presses, because LiveView locks a hook element while its events are pending. The key hook now sits on a hidden sibling element.

No Critical or Important finding is open.

## Try it

- **URL:** http://localhost:4825 (HTTP 200)
- **Preview processes** (started 2026-12-04 12:04:34 EST): the `sh -c 'tail -f /dev/null | mix phx.server'` wrapper **75183**, `tail` **75184** (it keeps the watchers' stdin open so CSS and JS rebuild), and the BEAM **75186**. Its watchers are tailwind **75365** and esbuild **75366**. Log: `/private/tmp/picker/preview/server.log`.
- **Older preview:** the first preview BEAM, PID 7515 (started 11:48:47), is stopped. I stopped it by PID because its Tailwind watcher had stopped rebuilding.
- **Scratch tmux:** server **6967** (`-L picker-scratch`, started 11:48:41). Its pane `%0` prints a line every second, shell **7101**. The preview uses this server for both sockets.
- **Environment:** `/private/tmp/picker/preview/env`. Database `foreman_picker_preview`, `PREVIEW=1`, `FOREMAN_ROLE=web`, config dir `/private/tmp/picker/preview/config`, stub `claude` and `pi` first on PATH.
- **Seed:** `. /private/tmp/picker/preview/env && cd /Users/ryanmessner/dev/foreman-worktrees/picker && mix run /private/tmp/picker/preview/seed.exs`. It truncates the preview's sessions and cards, then creates 12 live sessions and 3 pending cards; the ids are in `/private/tmp/picker/preview/fixtures.json`.
  - Sessions: main coordinator `foreman`; epics `release` and `navigation`; builds `release-build`, `release-docs`, `review-output`, `picker`, `peek`, `keys`, `status-line`, `ask-waits`, `docs-cleanup`.
  - States: 3 waiting on you, Working and Idle mixed; one ended build.
  - The keys regression run pinned `release-build`.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.4/walkthrough.json`, seed `[]` (the preview is already seeded). `check` is valid (6 steps) and `record` exits 0.
  - Video: `evidence/walkthrough-2/page@57d53ed92a201cc7f5275a95fe99c44b.webm`; I looked at the frames in `evidence/walkthrough-2/contact.png`.
  - Ryan answered "No button" on card 6462e6ae, so the recorder cannot open the picker. Each step names the keys to press in play mode.
  - The first recording, `evidence/walkthrough/`, failed on a quoted click selector. I kept it.

To stop, first confirm the PIDs, then stop them by PID:

```sh
ps -p 75183,75184,75186,75365,75366,6967,7101 -o pid=,lstart=,command=
kill -TERM 75186 75184 75183; tmux -L picker-scratch kill-server
```

## Open

- **Ryan to decide:** should Cmd+K and Ctrl+K also open the picker from inside a text box? This is the ticket-versus-spec wording above; it is built per the spec.
- **Possible follow-up, not filed:** the picker's page list and the side nav could share one list.
- **Possible follow-up, not filed:** the walkthrough tool has no key-press action. This is the second ticket in this epic to hit that limit.
- **Not checked:** Ryan's own use, the epic's outside check.

## Final gate

```text
Base full suite (c2a6d03, before changes)  2330 tests, 27 failures   evidence/base-test.log, base-failures.txt
Final full suite                           5 properties, 2370 tests, 27 failures   evidence/final-tests.log
comm -3 base final                         empty (evidence/failure-delta.txt)
Focused suites                             229 tests, 0 failures (evidence/focused.log); last picker/keys run 51 tests, 0 failures
compile --warnings-as-errors (test env)    exit 0 (evidence/gate-compile.log)
foreman.hygiene                            %{operator_path: 1}: tickets/fm-4sj.md, a tracked file this branch does not touch; the base has the same finding
format --check-formatted                   exit 0
python3 -m unittest (test/scripts)         OK
git diff --check                           clean
browser.cjs                                19 PASS, 0 FAIL
keys-regression.cjs (fm-df9.3)             13 PASS
verify ui                                  42 pages clean (36 picker states + 6 pages-only)
walkthrough check / record                 valid, 6 steps / exit 0
```

`mix precommit` stops at `foreman.hygiene` on the same single `operator_path` finding as the base. I ran each step after it on its own, as shown above. Mix ran only in this worktree, with `MIX_TEST_PARTITION=picker`, `TMPDIR=/private/tmp/picker/` and the shims removed from PATH. OTP is 29; there is no `.tool-versions` file.

## Round 2

### Merge

`feat/done-mark` (`5856b37`) is merged into `feat/picker`. The merge commit is `c2549a5` (on top of `4d32781`) and contains only the merge. The one conflict was in `assets/js/app.js`, on the hooks line. I kept both sides: `PickerBox` and `PickerList` from this branch, `PaneOutput` from done-mark. `panels.js` merged without a conflict; it keeps the picker focus code and gains done-mark's focused/blur reporting for the peek. Before committing, `mix compile --warnings-as-errors` exited 0.

### Changes after the merge (uncommitted, for you)

- **Done sessions are in the Idle group** (`lib/foreman/picker.ex:35-41`, mapping at `:40`). The picker shows the shared badge as it is, so a Done session's row says "Done" with the green badge. The `i` chip keeps Done sessions. When the later ticket adds the Done group and the `d` chip, this mapping moves to that group.
  - Tests: `test/foreman/picker_test.exs:122`, and `test/foreman_web/live/picker_live_test.exs` "a Done session is in the Idle group with its Done badge, and the i chip keeps it".
  - Red, then green: `evidence/r2-done-red.log`, `evidence/r2-done-green.log`.
- **Bug fixed: a space between the marked letters and the rest of a name.** Round 1's `mix format` split the `marked` component over several lines, so the browser showed "rel ease-build". That formatting was in the committed `4d32781`. I missed it because round 1's screenshots were taken before the format run. LiveView tests cannot see whitespace-only text, so the browser script checks it: `textContent` must be exactly `release-build` (`evidence/browser.cjs`, group 1). The script failed before the fix (`evidence/r2-marks-red.log`) and passes after. The fix is a `phx-no-format` span that keeps the parts on one line (`lib/foreman_web/live/picker_live.ex:391`).

### Picker position with and without a peek

The picker is already in the same place with and without a peek, centred in the window, as the Keys list is. No CSS change was needed. Measured on the merged tree (`evidence/r2-position.cjs`, `evidence/r2-position.log`):

```text
1440x900: without peek [left,top,width]=[400,108,640], with peek [400,108,640]; centre x=720 of 1440
820x1180: without peek [90,142,640], with peek [90,142,640]; centre x=410 of 820
390x844:  without peek [16,101,358], with peek [16,101,358]; centre x=195 of 390
```

At 1440 the peek covers the right half of the window (x 720 to 1440), so the centred picker sits partly over the peek. That overlap is what the screenshot shows. The picker's position did not move.

### A peek opened from the picker marks a Done session seen after 2 s

- **LiveView tests:** `picker_live_test.exs` "shift_enter opens a peek that marks a Done session seen after 2 s" and "peek_button opens …". Both open the peek from the picker, report the peek as visible and focused, and wait for `seen_at`; the time measured is at least 2,000 ms.
- **Browser** (`evidence/r2-browser.log`, last two group lines before the error check): Shift+Enter marked the session seen after 2205 ms; the Peek button marked it seen after 2231 ms. Each time it was not marked when the peek opened. Before opening, the row was in the Idle group with "Done".

### Checks

```text
Merge-side and picker touched suites      334 tests, 0 failures      evidence/r2-focused.log
Full suite (merged tree)                  5 properties, 2427 tests, 27 failures   evidence/r2-full-tests.log
comm -3 /private/tmp/main-health/a.txt    empty                       evidence/r2-failure-delta.txt
picker + keys suites after the marks fix  46 tests, 0 failures
format --check-formatted / compile --warnings-as-errors / git diff --check   exit 0
browser.cjs                               21 PASS, 0 FAIL (2 new Done groups)   evidence/r2-browser.log
keys-regression.cjs (fm-df9.3)            13 PASS                     evidence/r2-keys-regression.log
verify ui, results and picker over peek   12 pages clean (3 widths x 2 themes)
walkthrough check / record                valid, 7 steps / exit 0
```

**Screenshots:** results and the picker over a peek, retaken at 1440x900, 820x1180 and 390x844 in light and dark, after the marks fix. They are in `evidence/r2-screens-<size>-<theme>/`, with contact sheets in `evidence/r2-screens-<size>-<theme>-contact.png`. I looked at all of them:
- "release-build" reads as one word, with "rel" marked.
- finished-build shows the green Done badge, inside the Idle part of the ranked list.
- The picker sits at the same place over the peek.

### Try it (round 2)

- **Database:** `mix ecto.migrate` on `foreman_picker_preview` applied 20261203202852, 20261203210242 and 20261203213552 (`evidence/r2-preview-migrate.log`).
- **Seed:** the same command as before. `/private/tmp/picker/preview/seed.exs` now also creates `finished-build` (release, fm-r1.4), which is idle and marked not seen, so it shows Done. There are 13 live sessions (one Done) and 3 cards. The keys regression run pinned `release-build` again. After the browser runs I reset finished-build's `seen_at`, so it shows Done for you.
- **Preview:** restarted from the final tree on **http://localhost:4825**, started **2026-12-04 12:58:07 EST**.
  - bash wrapper **82161**, `sh -c 'tail -f /dev/null | mix phx.server'` **82168**, `tail` **82169**, BEAM **82170**.
  - Watchers: tailwind **82291**, esbuild **82293**.
  - The round-1 preview PIDs (75183, 75184, 75186) and the intermediate run (16012, 16201, 16203, 16204) are stopped by PID.
- **Scratch tmux:** unchanged. Server **6967**, pane shell **7101**, both started 11:48:41.
- **Walkthrough:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.4/walkthrough.json`, now 7 steps; the new step 5 covers the Done session.
  - Video: `/Users/ryanmessner/dev/foreman/builds/fm-df9.4/evidence/walkthrough-r2b/page@7ca19412d0d81bb8df1d782e6e3b978e.webm`. I looked at its frames in `evidence/walkthrough-r2b/contact.png`.
  - One frame in step 5 shows the board's "Not connected… Trying again" line while the page loads after `goto`. The step passed, and the server log has no error.
  - The first round-2 recording, `evidence/walkthrough-r2/`, failed: finished-build has a Peek button in both the Done strip and the tree, so the selector matched two buttons. I kept that recording.

To stop the preview, first confirm the PIDs, then stop them by PID:

```sh
ps -p 82161,82168,82169,82170,82291,82293,6967,7101 -o pid=,lstart=,command=
kill -TERM 82170 82169 82168 82161; tmux -L picker-scratch kill-server
```
