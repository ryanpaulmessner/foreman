# fm-df9.1 build report

The shared reader is implemented. No commits, pushes, ticket edits, or board restarts were made.

## Changed

- `lib/foreman_web/pane_reader.ex:21` owns initialization, timer effects, async capture results, output assigns, and persistence. It runs the unchanged `Foreman.PaneReader` machine in the caller's LiveView process.
- `lib/foreman_web/live/session_live.ex:20` uses the helper. Its callbacks delegate ticks, capture results, retries, view facts, and termination. The template is unchanged.
- `test/support/pane_reader_live.ex:5` is a second LiveView caller. `test/foreman_web/pane_reader_test.exs:21` tests it through real LiveView processes and a fake tmux runner.
- The save step is one small function at `lib/foreman_web/pane_reader.ex:87`, ready for the later save ticket.

The extraction follows the laziness-protocol principle: it moves the existing effects rather than adding a worker process or a second lifecycle.

## Decision

Card `95a987e5-9f46-4a38-9cdb-d3e62f554954` is answered **Keep existing behavior**. Regular polling stays at one second. Reopen and retry still read immediately, as the existing tests require. This resolves the brief's conflicting strict rate limit and unchanged-behavior requirements. Receipt: `evidence/decision.json:1`.

## Acceptance evidence

| Acceptance line | Evidence |
| --- | --- |
| Existing output tests pass unchanged | `test/foreman_web/live/session_output_live_test.exs:43`; `evidence/unchanged-contract.diff` is empty against the requested base. Included in the 158 passing tests at `evidence/final-gate.log:15`. |
| Second caller reads once per second only while shown and visible, and stops within 2 seconds | `test/foreman_web/pane_reader_test.exs:21` checks actual capture timestamps, rendered output, and no further calls for 2.1 seconds after either fact becomes false. `:43` also proves a late result after hiding neither publishes nor saves output. |
| Two readers on two panes do not affect each other | `test/foreman_web/pane_reader_test.exs:65` runs two isolated LiveViews. Hiding the first does not stop updates to the second. |
| Save the last screen on hide and close | `test/foreman_web/pane_reader_test.exs:33` asserts the latest hidden screen in Postgres. `:84` asserts the last shown screen after monitored normal shutdown. Disabling the save effect makes both assertions fail, `evidence/mutation-no-save.log:14`. |
| No visible change at both widths and themes | Each `evidence/before-<size>-<theme>.log:9` and `evidence/after-<size>-<theme>.log:9` records clean live and ended output pages. Sizes are `1440x900` and `820x1180`; themes are `light` and `dark`. Each matching folder contains its screenshots and `result.json`. |

I inspected `evidence/comparison-1440x900.png` and `evidence/comparison-820x1180.png`. Layout, controls, terminal styling, and saved output match. Running line numbers and elapsed-time labels differ because time passed between captures. All eight verify runs report zero console, page, network, and HTTP errors, with LiveView connected.

## Browser behavior

The preview used port 4815, database `foreman_shared_reader_preview`, a scratch config directory, stub `pi` and `claude`, and `shared-reader-scratch` for both tmux sockets. Workers were disabled with `PREVIEW=1` and `FOREMAN_ROLE=web`. One live pane printed a line per second; a second, ended session had a saved screen.

- `evidence/browser-updates.log:1` records output advancing from line 3235 to 3238 in 3.1 seconds.
- `evidence/browser-counts.log:1` records captures increasing from 269 to 273 while shown.
- `evidence/browser-counts.log:19` records 273 to 273 while hidden, after a two-second settling window.
- `evidence/browser-counts.log:39` records 276 to 276 after closing the browser, also after two seconds.
- `evidence/scratch-captures.log` contains the timestamped tmux calls.

The hidden check emulated `document.visibilityState = "hidden"` and dispatched the real `visibilitychange` event to the unchanged hook. It did not test native OS tab occlusion. Both headless and headed automation kept reporting visible after switching tabs. The closed check closed the actual browser.

Preview PID 29046 was stopped by PID. Port 4815 then refused connections. The scratch tmux server was stopped, and generated browser logs were moved out of the worktree. No live board database or pane was used.

## How the peek uses the helper

The interface is documented at `lib/foreman_web/pane_reader.ex:2` and demonstrated by `test/support/pane_reader_live.ex:5`.

1. Mount one reader LiveView for one session, assign that session as `:row`, and call `ForemanWeb.PaneReader.init/1`.
2. On the connected socket, call `step/2` with `{:view, %{live: ..., shown: ..., visible: ...}}`. The peek supplies its own open fact as `shown`.
3. Forward `:pane_tick` to `tick/1` and `handle_async(:pane_capture, result, socket)` to `captured/2`.
4. Read the `reader`, `shown`, and `retry_result` assigns. Send `:retry` through `step/2` for Try again now.
5. Send `:closed` through `step/2` when closing and from `terminate/2`.

A different session needs a fresh reader LiveView process. Do not reset the assigns and change `:row` while the old capture can still finish. The session page and peek can run together because their timers, async tasks, and assigns belong to separate processes.

The grid cannot use this helper unchanged. `Foreman.GridReader` uses batched captures and 3-second or 30-second intervals, rather than this reader's one-pane, one-second cycle. It already shares `PaneCapture`; a later grid change could share smaller capture or save steps while retaining its declared machine and batching. No grid code changed.

## Verification

Every Mix command ran in this worktree with shims removed from PATH, `MIX_TEST_PARTITION=shared-reader`, and `TMPDIR=/private/tmp/shared-reader/`. OTP is 29. The repo has no `.tool-versions`. The isolated test database was created and migrated first.

TDD evidence:

- RED: `mix test --max-cases 4 test/foreman_web/pane_reader_test.exs`. With the helper stub, the first capture assertion failed after two seconds. See `evidence/red.log:7`.
- GREEN: the implemented helper passed the same test, `evidence/green.log:1`.
- Mutation: removing the save effect caused both save assertions to fail. The effect was restored before the final gate.

Final commands and results:

```text
mix compile --warnings-as-errors                         exit 0
mix format --check-formatted                             exit 0
mix precommit --max-cases 4                              exit 1
  Repository hygiene failed: %{operator_path: 1}
baseline content scan with Foreman.Hygiene               %{operator_path: 1}
python3 -B -m unittest discover -s test/scripts           24 tests, OK
mix test --max-cases 4                                   5 properties, 1940 tests, 27 failures
base full suite                                         5 properties, 1937 tests, 27 failures
comm -3 base-failures.txt final-failures.txt               empty
git diff --check                                         exit 0
```

`mix precommit` stops at the existing hygiene failure. The later phases were run separately. The baseline scan uses the exact files at `07ce45baad83becf8ea769d8ac89862e41eb204e`, not current-file assumptions. Its script is `evidence/base_hygiene.exs`.

The full-suite logs and sorted failure lists are in `evidence/base-tests.log`, `evidence/final-tests.log`, `evidence/base-failures.txt`, and `evidence/final-failures.txt`. `evidence/failure-delta.txt` is empty. An intermediate run had a PaneEnvironmentTest failure; its isolated rerun passed, and the final full suite returned to the exact baseline failure list. CoordinatorIntegrationTest and CLITransportTest also passed their focused reruns.

The final touched-suite command was:

```sh
mix test --max-cases 4 \
  test/foreman_web/pane_reader_test.exs \
  test/foreman_web/live/session*_test.exs \
  test/foreman/pane_reader_test.exs \
  test/foreman/pane_capture_test.exs \
  test/foreman/session_captures_test.exs
```

Result: **158 tests, 0 failures**. Complete final gate output: `evidence/final-gate.log:1`.

## Review against the requested base

The axes ran sequentially without subagents. Detailed notes are in `evidence/review-standards.md`, `evidence/review-spec.md`, and `evidence/review-risk.md`.

- Standards: no findings. The unchanged declared machine still decides transitions. No new lifecycle or UI behavior was added.
- Spec: no open findings. The rate ambiguity was resolved by the decision card. Every ticket acceptance line has evidence above.
- Risk: one minor interface-doc finding fixed. The first wording suggested resetting the reader for another session in the same process. The doc now requires a fresh process so an old capture cannot be attributed to a new session. The final 158-test gate passed after that fix.

The safety fact is that effect execution and async result delivery still belong to each owning LiveView. The pinned Phoenix async implementation was inspected, and real two-reader, delayed-result, and teardown tests prove that fact. No Critical or Important findings remain.

## Open and not verified

- The baseline hygiene failure and 27 existing full-suite failures remain. None is new in the final comparison.
- Native OS background-tab visibility was not verified. The browser check covers the actual hook with an emulated visibility event, and capture counts prove that reading stops.
- The peek UI and same-process target replacement are not part of this ticket. The next ticket must use a fresh reader process when changing sessions.

## Try it

The coordinator committed the change as `7c8b91767470329ca6e1c748c6b8013a02504b2f`. The preview was restarted at that commit and is **left running** for Ryan. The worktree remains clean. This supersedes the earlier preview shutdown noted above.

- Preview URL: http://localhost:4815
- Live session: http://localhost:4815/sessions/dce7f524-3333-41b9-9dcf-b73aa93e89ce?tab=output
- Ended session: http://localhost:4815/sessions/0833a654-9547-4a72-92e6-e247c5ff0ad6?tab=output
- Preview BEAM PID: `9226`.
- Scratch tmux server PID: `9223`.
- Scratch pane shell PID: `9224`, pane `%0`. It prints a numbered line each second.
- Preview log: `/private/tmp/shared-reader/try-it-preview.log`.

The process environment has `FOREMAN_SESSION=try-it-fm-df9.1`, `PORT=4815`, `FOREMAN_ROLE=web`, and `PREVIEW=1`. It uses database `foreman_shared_reader_preview`, config directory `/private/tmp/shared-reader/config`, and `shared-reader-scratch` for both tmux sockets. The stub `pi` and `claude` in `/private/tmp/shared-reader/bin` are first on PATH. The ended session retains its saved screen.

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-df9.1/walkthrough.json`.

The five steps open Recent output, verify that its final numbered line changes from even to odd, switch to Timeline, return to Recent output, and check the ended session's saved screen. The end-anchored checks cannot both pass against the same output text.

```sh
node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs check \
  /Users/ryanmessner/dev/foreman/builds/fm-df9.1/walkthrough.json

node /Users/ryanmessner/.agents/skills/walkthrough/scripts/walkthrough.cjs record \
  /Users/ryanmessner/dev/foreman/builds/fm-df9.1/walkthrough.json \
  --url http://localhost:4815 \
  --out /Users/ryanmessner/dev/foreman/builds/fm-df9.1/evidence/try-it
```

Both commands exited 0. All five checks passed. I inspected the recording's contact sheet. Evidence: `evidence/try-it-result.txt` and `evidence/try-it-record.log`.

Video: `/Users/ryanmessner/dev/foreman/builds/fm-df9.1/evidence/try-it/page@38737851674c506b5bbfb7827e1c65b4.webm`.

To stop this preview, first confirm the PIDs still identify these processes, then stop only those PIDs:

```sh
ps -p 9226,9224,9223 -o pid=,ppid=,command=
kill -TERM 9226 9224 9223
```

This stops the preview, printing shell, and scratch tmux server. It leaves the scratch database and saved evidence intact.
