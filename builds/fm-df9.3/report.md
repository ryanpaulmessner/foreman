# fm-df9.3: keyboard keys for the board

Built on `feat/keys` in `/Users/ryanmessner/dev/foreman-worktrees/keys`, uncommitted, base `48459de1f6004193d8fb24129ca949ad6b9d75e2`. No commits, pushes, ticket edits, live-board restarts or `foreman_dev` access. Paths under `evidence/` are relative to this report's folder.

## What changed

- `lib/foreman/keys.ex` (new): the key table. `bindings/0` lists j, k, Enter, Space, n, g, the six `g` page keys (n s a i w p), ? and Esc, each with its label and description. A small declared `Foreman.Fsm` machine (`ready` / `go`) holds the `g` prefix; any other key or a focus change resets it. `/` and Cmd+K are not bound.
- `lib/foreman/panels.ex`: the panel machine gains `keys_open` and `keys_over_peek` and a `keys` event. `?` opens the key list over the page or the peek. `?`, Esc, Close or a click outside closes only the key list. `navigate` closes everything. The doc is regenerated in `docs/machines/panels.md`, and `docs/machines/keys.md` is new.
- `lib/foreman_web/panels.ex`: renders the Keys dialog from `Foreman.Keys.bindings/0`. It has the title "Keys", a two-column table and the line "Esc closes this. Keys do nothing while you type in a box." It sends the table and the prefix machine to the browser as data, the same way `NotificationPermission` does. While the key list is open, the peek underneath is `inert` and keeps its reader and its `?peek=` URL. Fixed during the browser checks: a ticket sheet's own URL patch no longer closes a peek on pages that do not keep the peek in the URL.
- `assets/js/keys.js` (new) and `assets/js/panels.js`: one key handler applies the table. It does nothing when Ctrl, Alt or Cmd is down, while the user is composing text, or while a Fluxon sheet is open (the sheet's own Esc goes first). In an input, textarea, select or editable area, only Esc acts. j and k move through visible `[data-key-row]` elements in the order drawn. Enter opens the row's address. Space opens the row's peek. Panel focus works as a stack: each panel returns focus to the element that had it before the panel opened.
- `lib/foreman_web/keys.ex` (new), mounted in `RequestCount`: server side of the keys. It handles `g` navigation, `n` (the next card in `Requests.pending_visible/0` order, the same order as Needs you, wrapping after the last card; with no cards, nothing happens) and Enter. Enter accepts only `/sessions/<id>` or `/needs-you?card=<id>`.
- Row markers: `data-key-row` / `data-key-peek` on the Pinned, Waiting on you and tree rows (`sessions_live.ex`), on grid cards (`session_grid.ex`) and on Needs you card rows (`needs_you_live.ex`). Folded tree rows are `hidden`, so j and k skip them.
- Needs you's document panel no longer listens for every Esc on the page (`phx-window-keydown` removed). The shared handler closes it only when no board panel is above it.
- `assets/css/app.css`: a 2 px `var(--primary)` outline for the highlight, plus Keys dialog styles (five lines).

## Acceptance evidence

| Acceptance | Evidence |
|---|---|
| The key table has an Elixir test, and a test fails when a key is in the handler's table and not in the `?` list | `test/foreman/keys_test.exs:4` (exact table, picker keys unbound), `:23` (prefix). `test/foreman_web/live/keys_live_test.exs:105` compares every binding sent to the handler (`data-keys`) with the rendered Keys rows. Mutation proof: dropping `j` from the list made it fail (`evidence/table-drift-mutation.log`), and I then reverted the change. |
| j and k move through the tree and grid and the Needs you list in drawn order, skipping folded rows; Enter opens; Space opens the peek | Order: `keys_live_test.exs:6` (Pinned, then tree; folding hides children; grid order and peek target) and `:65` (Needs you rows). Enter: `:39`. Real keys: `evidence/browser.log:1-3,7`. |
| With the cursor in a card's text box and in Send message, j, n, g and ? type their letter and do nothing else | `evidence/browser.log:4-6` (Answers search box, Send message, card text box). |
| n with two pending cards opens the first, then the second, then the first; with no cards it does nothing | `keys_live_test.exs:65`; real keys `evidence/browser.log:7` (three cards cycle and wrap). |
| Each g key goes to its page and closes an open peek | `keys_live_test.exs:55`; real keys for all six `evidence/browser.log:8`. |
| ? opens the key list, also over a peek; Esc or ? closes it and leaves the peek | Machine: `test/foreman/panels_test.exs:4`. Same reader process and URL kept: `keys_live_test.exs:121`. Real keys and focus: `evidence/browser.log:1`. |
| Document panel with a peek over it: one Esc closes the peek, a second the document panel. With the request drawer open, Esc closes the drawer only | `evidence/browser.log:10-12`, which also covers the ticket sheet and Esc inside a text box. Updated LiveView test: `test/foreman_web/live/card_shared_fixes_test.exs:146`. |
| A key with Ctrl, Alt or Cmd down does nothing | `evidence/browser.log:9` (Ctrl/Alt/Meta + j, n, g, ?: no highlight, no Keys list). |
| `verify ui` of the highlight and the key list at 1440 and 820, light and dark | See Screenshots. |

## Screenshots (all looked at)

Five states: highlight on a tree row, on a grid card and on a Needs you row; the Keys list alone; the Keys list over a peek. Each set was captured at 1440x900, 820x1180 and 390x844, in light and dark, with `verify ui --viewport-only`. The states were set up by pressing real keys before capture (`evidence/verify-setup.cjs`). All 30 pages are clean: no console, LiveView or layout findings, only the existing muted-text contrast warnings.

- `evidence/screens-1440x900-light/`, `-dark/`, `screens-820x1180-light/`, `-dark/`, `screens-390x844-light/`, `-dark/`. Contact sheets: `evidence/screens-<size>-<theme>-contact.png`.
- A `--matrix` run of the same five states exits 0: `evidence/matrix-run/`, `evidence/matrix.log`.

What I saw: the outline is clear on the first tree row, the first grid card and the second Needs you row, in both themes. The Keys dialog is centred and readable, and over a peek it dims the peek. At 820 and 390 the dialog fits the screen and the "g then x" labels do not wrap. At 390 the tree names truncate as they did before this change (phone width is a non-goal of the epic).

## Browser check script

`evidence/browser.cjs` runs against the preview with real key presses. It passes all 12 groups (`evidence/browser.log`). Beyond the table above, it checks that focus stays inside the Keys list when you press Tab, and that Esc returns focus to the exact control in the peek that had it.

## Tests and gate

Mix runs used `MIX_TEST_PARTITION=keys`, `TMPDIR=/private/tmp/keys/`, shims removed from PATH, OTP 29, and no `.tool-versions` file.

```text
Base full suite         2249 tests, 28 failures   evidence/base-tests.log, base-failures.txt
Final full suite        2259 tests, 27 failures   evidence/final-tests.log, final-failures.txt
comm -3 base final      only the base's PaneEnvironment flake (base side); no new failure  evidence/failure-delta.txt
Flaky suites alone      PaneEnvironment 1/0, CoordinatorIntegration 2/0, CLITransport 14/0
Focused suites          118 tests, 0 failures (keys, panels, peek, sessions, session, needs you, card list, card shared)
compile --warnings-as-errors  exit 0
format --check-formatted      exit 0
foreman.hygiene               %{operator_path: 1}; the base has the same finding (evidence/base-hygiene.log)
python script tests           OK
git diff --check              clean
verify css-tokens             33 tokens, 1 dynamic skipped, no findings
```

`mix precommit` stops at `foreman.hygiene` with the same single `operator_path` finding as the base. Everything after it (format, Python, tests) was run on its own, as shown above. The 27 remaining failures are the base's environment failures (journal locks, beads commands, inotify, SessionsTest `claude_unavailable`).

TDD record: the first run of each test failed for the expected reason. See `panels-red.log`, `keys-red.log`, `keys-ui-red.log`, `navigation-red.log`, `rows-red.log`, `sheet-red.log`, then the matching `-green.log` files.

## Review (Standards, Spec, Risk, run one after another)

- **Standards** (`evidence/review-standards.md`): I flagged focus being restored before `inert` was cleared, but the stronger browser check passed and the finding is retracted. I still moved `inert` and `aria-modal` into the server template, and removed a comment that only narrated the code. No Critical or Important finding remains. The row highlight ID is data passed to the declared machines, not a status of its own.
- **Spec** (`evidence/review-spec.md`): no finding. Nothing from the picker or the Done part of `n` was built.
- **Risk** (`evidence/review-risk.md`): fixed the ticket sheet closing an ephemeral peek (regression test `keys_live_test.exs:30`). The old document-panel Esc test had to change because its window listener is gone. Real Esc order with Fluxon's capture listener is proven in the browser. No Critical or Important finding remains.

## Try it

The preview is running on the current worktree code; the dev reloader picks up edits.

- URL: **http://localhost:4823** (HTTP 200 on `/sessions`)
- Preview BEAM PID **3345**, log `/private/tmp/keys/server.log`, env `/private/tmp/keys/env`: database `foreman_keys_preview`, `PREVIEW=1`, `FOREMAN_ROLE=web`, config `/private/tmp/keys/config`, both sockets `keys-scratch`, stub `pi` and `claude` first on PATH.
- Scratch tmux server PID **99424** (`-L keys-scratch`); printing pane `%0`, shell PID **99559**.
- Seed: 3 coordinators with 3 builds each (one pinned), 3 pending cards (`/private/tmp/keys/seed.exs`, ids in `/private/tmp/keys/fixtures.json`). The browser script folds `foreman` and opens and closes panels; the data stays valid for re-runs.
- Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-df9.3/walkthrough.json`. `check` is valid (6 steps) and `record` exits 0. Video: `evidence/walkthrough-3/page@9ac9a76fe1ac24baaafb447f8d13917b.webm`, frames in `evidence/walkthrough-3/contact.png`. The recorder can only goto, click, fill and wait, so each step tells Ryan which keys to press in `play` mode. Key behaviour itself is proven by `browser.cjs`. Earlier failed recordings, `walkthrough/` and `walkthrough-2/`, are kept: one had a selector that matched 16 rows, and in the other the narration panel covered the peek's Close button.

To stop, first confirm the PIDs, then stop them by PID:

```sh
ps -p 3345,99424,99559 -o pid=,command=
kill -TERM 3345 99559 99424
```

## Open

- No new ticket needed. Possible follow-up: the walkthrough tool has no key-press action, so a recorded demo cannot show keys.
- Not checked: native OS-level shortcuts outside the browser, and Ryan's five real card answers (the epic's outside check).

## Round 2

### Merge

`git fetch origin`, then I merged `origin/main` (`facfb4848675f9589469751cc7db6286539e31b1`, "Merge pull request #58 … feat/peek") into `feat/keys`. My work was still uncommitted, so I stashed it first and restored it after the merge. The merge was a fast-forward, so there is no merge commit: `HEAD` is now `facfb48`. There were no conflicts; main touched only session capture and session status files. The preview database had no new migrations ("Migrations already up"). I made no other commit.

### Coordinator finding (Important): Enter and Space took over focused controls (fixed)

Cause: the key handler runs in the capture phase and only exempted text boxes. With a row highlighted, Enter or Space on a focused button, link or summary opened the highlighted row (or its peek) and blocked the control's own action.

Fix, in `assets/js/keys.js`: Enter (open) and Space (peek) now act on the highlight only when focus is on the page body, on the highlighted row, or on an element that is not a control. When focus is on a control they pass through untouched. Controls are links with an address, `button`, `summary`, media with controls, ARIA button, link, menu item, tab, checkbox, radio, switch, option and combobox roles, and anything else in the tab order except the key rows themselves.

My decision for j and k on a focused control: they still move the highlight and leave focus where it is. A focused button does nothing with j or k by itself, so taking those keys loses nothing. The browser script checks this.

### Evidence

- RED: with the new guard line removed, the new browser case failed. Enter on a focused Peek button did not open that button's peek, because the handler acted on the highlighted row instead (`evidence/r2-controls-red.log`).
- GREEN: `evidence/browser-r2.log`, all 13 groups pass.
  - `:2`: Tab-style focus on another row's Peek button, then Enter and then Space. The button's own peek opens for that session, the address becomes `?peek=<that session>`, the highlighted row does not open, and after Esc the highlight is unchanged.
  - `:2`, continued: on that row's Focus terminal button, Enter and Space run Focus (its result line shows), and no peek opens and the page does not change. j with the button focused moves the highlight and the button keeps focus; k moves it back.
  - `:4`: after a click on Grid, focus stays on the Grid button. Enter and Space leave the page on `/sessions` with the grid shown and no peek. After clicking away from the button, Enter opens the highlighted card's session.
  - Groups 1, 3 and 5–13 are the round-1 checks, still passing.
- Focused suites on the merged tree: 132 tests, 0 failures (`evidence/r2-focused.log`). This adds `session_output_live_test.exs`, because main changed the output tab.
- Full suite on the merged tree: 2290 tests, 27 failures. `comm -3` against the base list shows only the base's PaneEnvironment flake, on the base side; there is no new failure (`evidence/r2-failure-delta.txt`). `compile --warnings-as-errors` and `format --check-formatted`: exit 0.
- Walkthrough on the restarted preview: `check` is valid (6 steps) and `record` exits 0. Video: `evidence/walkthrough-r2/page@2eacd846faf8f586591e798a858b8cf0.webm`. I looked at the frames in `evidence/walkthrough-r2/contact.png`.

Review of the round-2 change, axes run one after another:
- Standards: a small, data-only selector constant (`nativeControls`); no new state and no comments.
- Spec: Enter and Space still open the highlighted row from the page itself; nothing else changed.
- Risk: the guard covers only Enter and Space. Esc, n, g and ? still act on a focused button, which has no native action for those keys.

No Critical or Important finding remains.

### Try it (updated)

I restarted the preview on the merged tree.

- URL: **http://localhost:4823**
- New preview BEAM PID: **83347**. PID 3345 is stopped.
- The scratch tmux server and pane are unchanged: tmux server PID **99424**, pane `%0`, shell PID **99559**.

To stop, first confirm the PIDs, then stop them by PID:

```sh
ps -p 83347,99424,99559 -o pid=,command=
kill -TERM 83347 99559 99424
```

## Try it on 339ba85

I made no commit. `HEAD` is `339ba85fa111414323a902f8f5f9c730ee6ccd08`, the coordinator's merge of `origin/main` at `9ebb867`, and the worktree is clean.

### Preview

- **URL:** http://localhost:4823
- **Preview BEAM PID:** **34851**, started **2026-12-04 11:18:10 EST**, from HEAD 339ba85.
  - The old PID 83347 was stopped by PID before the restart.
  - Assets were rebuilt first.
  - Log: `/private/tmp/keys/server.log`.
- **Database:** `mix ecto.migrate` on `foreman_keys_preview` applied `20261203220145` (preserve card question text).
- **Seed:** the seed ran again after truncating that database's `agent_sessions` and `approval_requests`. It gives 3 coordinators with 3 builds each, one pinned build and 3 pending cards; the new ids are in `/private/tmp/keys/fixtures.json`.
- **Sessions marked Idle:** I sent each seeded session's "output changed", then "quiet" events, so they show Idle and Send message is on.
- **Scratch tmux:** unchanged. Server PID **99424** (`-L keys-scratch`), pane `%0`, shell PID **99559**.
- **Other settings:** `PREVIEW=1`, `FOREMAN_ROLE=web` and both tmux sockets set to `keys-scratch`, as before.

To stop, first confirm the PIDs, then stop them by PID:

```sh
ps -p 34851,99424,99559 -o pid=,command=
kill -TERM 34851 99559 99424
```

### Checks on 339ba85

- **`evidence/browser.cjs`:** all 13 groups pass (`evidence/browser-339ba85.log`).
- **Needs you card with the new Ask queue** (`evidence/ask-check.cjs`, log `evidence/ask-check-339ba85.log`):
  - I typed "Which order j n g ? Space k", including spaces, into the card text box (`#card-text-<id>`). The text appears as typed. The Keys list does not open, no row is highlighted and the address does not change.
  - With a row highlighted by `j`, I focused Ask and pressed Enter. The browser sent the card form to the server: `"event":"resolve"`, value `...decision[note]=Which+order+j+n+g+%3F+Space+k&action=ask`. The card then showed "Waiting to send: foreman-2 is working. Cancel". The highlighted row did not open.
  - The first attempt, on card 1, also queued its question, but my script's frame filter missed the message, so the check failed. On a re-run, the Ask button was disabled because that card already had a question waiting. Its card now holds one cancelled note (`queued_notes`); I recorded the clean pass on card 2.
  - I cancelled both waiting questions with each card's Cancel button, so the preview starts with no question waiting.
- **Walkthrough:** `walkthrough.json` now uses the new seed's session and card ids.
  - `check` is valid (6 steps) and `record` exits 0.
  - **Video:** `/Users/ryanmessner/dev/foreman/builds/fm-df9.3/evidence/walkthrough-339ba85/page@15e6a21b6da71e2014539d7a47549b98.webm`
  - I looked at the frames in `evidence/walkthrough-339ba85/contact.png`.
