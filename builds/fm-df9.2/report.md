# fm-df9.2 build report

The peek panel is implemented. No commits, pushes, merges, ticket edits, or live-board restarts were made.

## Changed

- `lib/foreman/panels.ex:1` declares the page-only and peek-open states. `docs/machines/panels.md` is generated from it. The browser receives the same transition table.
- `lib/foreman_web/panels.ex:6` installs shared page hooks for opening, closing, and address updates. The layout mounts one `PeekLive` child for the selected session.
- `lib/foreman_web/live/peek_live.ex:8` owns that session's reader process. Replacing the target mounts a new process. It uses the existing shared reader without changing it.
- `assets/js/panels.js:1` handles Esc, focus containment and restoration, and browser visibility. The panel closes before the Needs you document panel on Esc.
- Tree rows, grid cards, and Waiting on you rows have an eye button beside the existing controls. The Asked by name opens the peek. Unknown sources have no peek.
- Sessions and Needs you retain `peek=<id>` beside their existing query values. Other pages do not change their address.
- The panel shows the shared state badge, kind, parent, end reason, output, and saved-screen reason. Focus terminal uses `SessionControls` and reports errors or an unattached terminal client.

The session page changed only to pass shared layout assigns. Its output template and `ForemanWeb.PaneReader` are unchanged.

## Rate decision

Ryan answered **Keep existing behavior** on card `fd0ac167-6663-4341-ae6b-b8de34d31e75`.

Regular polling stays at one second. Reopen, visibility restoration, and Try again now retain the shared reader's immediate reads, which can occur less than one second after a previous read. This resolves the brief's strict-rate wording without changing the session output tab. Receipt: `evidence/decision.json:1`. After the answer, the focused gate passed 14 tests: `evidence/decision-gate.log:1`.

## How a page opens the peek

Use `ForemanWeb.Panels.button` with `id`, `session_id`, and `name`, or dispatch this event from a control:

```elixir
JS.dispatch("foreman:panels", detail: %{event: "peek", id: session.id})
```

Every routed board page gets the shared hooks through `ForemanWeb.RequestCount`. Its layout receives `socket={@socket}` and `panels={@panels}`. Pages need no peek event handlers or pane-reader callbacks. A nested `PeekLive` owns capture, timers, and saved output. Its session ID stays fixed for its lifetime.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| From a card with typed text, live output within 2 seconds; Esc keeps the card and text | `test/foreman_web/live/peek_live_test.exs:187`; `evidence/browser-checks.log:1-4` records output in 113 ms, changing output, focus containment, and retained text. Screenshot: `evidence/card-with-draft.png`. |
| Read only while open and visible; stop within 2 seconds | `test/foreman_web/live/peek_live_test.exs:19` observes no capture before visibility, then no further capture for 2.1 seconds after hiding or closing. The shared helper's cadence test remains at `test/foreman_web/pane_reader_test.exs:21`. The approved immediate-read exception is above. |
| Reload on Sessions and Needs you retains peek; Back closes it; stale ID shows not found | `test/foreman_web/live/peek_live_test.exs:95`; stale state at `:67`; browser Back and reload checks at `evidence/browser-checks.log:5-6`. Both routes appear in the screenshot sets. |
| Each body state has a LiveView test | Loading and live at `test/foreman_web/live/peek_live_test.exs:19`; saved screen at `:40`; error with old output at `:74`; no saved screen at `:218`; not found at `:67`. |
| No Peek for the current session on its page; another session starts only its own reader | `test/foreman_web/live/peek_live_test.exs:120`. Replacement and shutdown are covered at `:136`; replacement during a blocked capture cannot save old output under the new ID at `:155`. |
| Peek and Focus terminal do not make a row taller | `assets/css/app.css:85-91` keeps the controls side by side. `evidence/browser-checks.log:8-9` records a 46 px tree row with and without Peek. Grid screenshots show the paired controls on the existing header line. |
| Focus stays inside and returns to the opening control | `evidence/browser.cjs:16-20` cycles Tab and Shift+Tab, then checks the opening control after Esc. Results: `evidence/browser-checks.log:3-4`. |
| Verify live, ended, error, and not found at 1440 and 820 in both themes | All 48 final captures below passed `verify ui`. They also cover 390, loading, empty, Needs you, and Grid. See each `evidence/ui-<size>-<theme>.log:8` and `evidence/ui-grid-<size>-<theme>.log:8`. |

Additional browser checks cover the Waiting strip, Open page navigation, outside-click close, and Esc ordering with the document panel. Results are at `evidence/browser-checks.log:7-14`.

## Screenshots

Each folder contains these images:

| Image | State |
| --- | --- |
| `01-sessions_peek_dbecdfa0_5e9c_4910_819d_22.png` | Live, tree |
| `02-sessions_peek_1db61f9c_ebf5_45ae_883d_7f.png` | Ended, saved screen |
| `03-sessions_peek_b2f6bf35_f744_46a7_a3ef_d9.png` | Ended, no screen |
| `04-sessions_peek_ee683bba_59aa_4232_9cfc_d4.png` | tmux error |
| `05-sessions_peek_14237cac_b276_41f7_a95e_62.png` | Loading |
| `06-sessions_peek_stale.png` | Not found |
| `07-needs_you_card_04624dbc_7732_4489_9424_b.png` | Live over an open card |
| `08-grid.png` | Live, grid |

Folders, relative to this report:

- `evidence/screens-1440x900-light/`
- `evidence/screens-1440x900-dark/`
- `evidence/screens-820x1180-light/`
- `evidence/screens-820x1180-dark/`
- `evidence/screens-390x844-light/`
- `evidence/screens-390x844-dark/`

I inspected every state in the six `evidence/states-<size>-<theme>.png` contact sheets. I also inspected the corrected Grid captures in `evidence/grid-final.png` and the typed-card screenshot. At 820 the panel covers the full content area and the nav is dimmed and blocked. At 390 the panel fits the viewport. Full-page captures also include the long underlying page below that viewport.

All final UI runs report zero console errors, page errors, failed HTTP responses, or network failures, with LiveView connected. Disabled Focus buttons produce contrast warnings, not failures.

The explicit size/theme runs use `--local-storage phx:theme=<theme>`. A separate `--matrix` run was clean, but its theme setter uses ReportSystem's `ihs-*` values, so the explicit runs are the theme evidence. Grid runs used a temporary HOME with a cookie-free browser state containing only the grid-view preference, then set the theme through the CLI. This avoids the CLI's single `--local-storage` limit. Scripts are saved in `evidence/screens.sh` and `evidence/grid-screens.sh`.

## Tests and final gate

Mix ran only in this worktree, with shims removed from PATH, `MIX_TEST_PARTITION=peek`, and `TMPDIR=/private/tmp/peek/`. OTP is 29; the repo has no `.tool-versions`. The isolated test database was created and migrated before the baseline suite.

Failing-first evidence is saved in `evidence/machine-red.log`, `peek-red.log`, `live-red.log`, `params-red.log`, `ended-copy-red.log`, and `focus-red.log`.

Final results:

```text
mix compile --warnings-as-errors             exit 0
mix format --check-formatted                 exit 0
mix precommit --max-cases 4                   exit 1, existing operator_path hygiene finding
baseline hygiene scan at requested SHA       %{operator_path: 1}
python3 -B -m unittest discover -s test/scripts 24 tests, OK
focused peek/output/card suites              162 tests, 0 failures
mix test --max-cases 4 --seed 456851           5 properties, 1954 tests, 27 failures
baseline full suite                          5 properties, 1940 tests, 27 failures
comm -3 base-failures.txt final-failures.txt   empty
verify css-tokens                            clean, 65 tokens, 4 dynamic tokens skipped
git diff --check                             exit 0
post-decision focused gate                   14 tests, 0 failures
```

`mix precommit` stops at the existing hygiene failure. Its remaining phases were run separately. The baseline hygiene script reads the exact files at `7c8b91767470329ca6e1c748c6b8013a02504b2f`.

Complete output: `evidence/final-gate.log:1`, `evidence/final-tests.log`, `evidence/css-tokens.log`, and `evidence/decision-gate.log`. The sorted failure lists are `evidence/base-failures.txt` and `evidence/final-failures.txt`; `evidence/failure-delta.txt` is empty. An intermediate PaneEnvironmentTest failure passed alone. CoordinatorIntegrationTest and CLITransportTest also passed their focused reruns. The final full suite returned to the exact baseline list.

## Review against the requested base

Standards, Spec, and Risk ran sequentially without subagents. HEAD still equals the requested base; this review covers the explicitly requested uncommitted build.

- Standards: fixed the adapter to render its stored machine state and accept only declared events. Updated the source component's outdated link description.
- Spec: fixed the ended and saved-screen reasons, removed duplicate parent wording, and checked all entry points and Esc ordering.
- Risk: added feedback for Focus terminal failures. Added a blocked-capture replacement test proving that output cannot be saved under the replacement session's ID.

The final gate passed after these fixes. No Critical or Important findings remain. Detailed reviews are in `evidence/review-standards.md`, `evidence/review-spec.md`, and `evidence/review-risk.md`.

The state-machine-skeleton principle guided the panel design: the server and browser use the same declared transitions rather than separate dialog status flags.

## Preview cleanup and limits

The preview used port 4818, database `foreman_peek_preview`, scratch config under `/private/tmp/peek`, stub `pi` and `claude`, and `peek-scratch` for both tmux sockets. Ten scratch panes included changing output and an idle session. Saved, empty, error, loading, and card states were seeded in the scratch database. The preview runner simulated tmux error and delayed capture for two scratch targets.

Preview PID `13493`, scratch tmux server PID `9723`, and its pane processes were stopped by explicit PID. Port 4818 then refused connections. Cleanup evidence is in `evidence/cleanup.log`. The browser was closed. No live board database or pane was used.

Native OS background-tab reporting and a physical terminal-client focus switch were not exercised. Fake-runner tests cover visibility, capture shutdown, and Focus failure handling; the existing control implementation is reused. The 27 baseline failures and baseline hygiene finding remain unchanged. No new follow-up work or ticket is required for this build.
