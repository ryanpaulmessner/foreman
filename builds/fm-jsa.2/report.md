# fm-jsa.2: one typing function

## Result and deployment dependency

Implemented in this worktree, without commits, pushes, ticket changes, or deployment. Base and HEAD remain `d977a5fac0fbbd4b2ac5c8943406b87f2deb1b9c`.

**Do not deploy before the session-status prerequisite.** This branch still uses pane activity to mark a session working in `lib/foreman/agent_sessions.ex:309-327`. Paced typing can trigger that observer and cause the second idle check to withhold Enter. Ryan answered **Finish with dependency noted** on decision `d65de917-ab65-4ffa-a730-6e5ff1a374b9`. Both idle checks remain. This report does not claim that the old observer is suitable for the finished safe-send feature.

## Changed

- `Foreman.PaneTyper.type/6`, at `lib/foreman/pane_typer.ex:29`, returns `:entered`, `:not_entered`, `:refused` before any key, or `:failed_while_typing`.
- It takes the pane lock, runs caller identity checks, reads an empty box, checks readiness, types once, reads back, checks equality and readiness, then sends Enter. It never removes text or retries.
- Claude uses styled captures and 20-grapheme chunks 80 ms apart. Pi uses plain captures and one literal batch. The final render delay defaults to 150 ms.
- `Foreman.PaneTyping` declares the attempt states. Its generated document is `docs/machines/pane_typing.md:1`.
- The lock uses `{PaneTyper, socket, pane}` as its resource and the calling PID as its requester. It serializes processes on one board node. Owner death or a board restart releases it without replay. It does not coordinate separate board instances. The existing queue still saves its claim before typing and fails an unfinished claim rather than retrying it.
- Test tmux runners now redraw input. `test/fixtures/prompt_boxes/echo_editor.py:1` is a synthetic terminal editor for transport tests, not a real Claude capture.

No page, copy, JavaScript, dependency, or database schema changed. No browser check was needed.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| Text added between typing and Enter produces not entered, with no Enter | `test/foreman/pane_typer_test.exs:22,29`; real runs in `evidence/claude-mixed.log:1` and `evidence/pi-mixed.log:1` |
| Two callers for one pane never mix their text | Two real processes at `test/foreman/pane_typer_test.exs:71`; other panes and servers at `:206`; owner death at `:225` |
| Continue, model pin, and the close-out nag path withhold Enter on other text | `test/foreman/guarded_continue_test.exs:4,30,47,56`; the nag's default delivery function at `test/foreman/guarded_delivery_test.exs:15` |
| An unreadable box receives no key | `test/foreman/pane_typer_test.exs:42`; caller cases at `test/foreman/guarded_delivery_test.exs:148` and `test/foreman/guarded_continue_test.exs:97,149` |
| Raw line typing goes through the function, with the approved Reply/options exceptions | AST allowlist at `test/foreman/typing_call_sites_test.exs:4`; shared-lock tests for both exceptions at `test/foreman/locked_reply_test.exs:4` |
| Existing queue, Send message, Ask, and Continue behavior passes | `evidence/final-focused.log:1`: 241 tests, 0 failures. The full suite has exactly the original 27 failing test names |

Other rules and interfaces:

- Four result cases: `test/foreman/pane_typer_test.exs:5,13,22,36`.
- Idle before typing and before Enter: `test/foreman/pane_typer_test.exs:48,59`; fresh lifecycle changes at `test/foreman/guarded_delivery_test.exs:77,90`.
- No automatic second attempt after partial delivery: `test/foreman/guarded_delivery_test.exs:112,127`. `not_entered` does not map to retryable `prompt_busy`.
- Cancellation and restart recovery remain on the existing queue. `test/foreman/queued_notes_test.exs:165,186,200` covers no second typing after failure, persisted claims older than the limit, and withdrawal. They pass in the focused gate.
- Claude suggestion replacement and suggestion-only refusal: `test/foreman/pane_typer_test.exs:163,172`. These use the saved real suggestion and replacement captures from fm-jsa.1. Empty text cannot submit a suggestion, at `:122`.
- Pi process identity remains checked, at `test/foreman/guarded_delivery_test.exs:60`. Continue retains its digest check, at `test/foreman/guarded_continue_test.exs:88`.

## Typing call sites and old outcomes

The shared mapping is at `lib/foreman/pane_typer.ex:38`: entered becomes `:ok`; refused becomes `{:error, :prompt_busy}`; not entered and failed while typing become the existing `{:error, :tmux_unavailable}`. Queue callers request the existing `{:typing, reason}` tag for either terminal typing result.

| Path and call site | Checks retained or added | Result mapping |
| --- | --- | --- |
| Queue, `lib/foreman/queued_notes.ex:165,207` | Target row, durable claim, preflight; fresh lifecycle and box checks inside the lock | Entered marks sent. Refused returns to queued. Either terminal typing result marks failed, never queued |
| Send message, `lib/foreman/session_controls.ex:223` | Control machine, owned pane and directory, current lifecycle, empty box and read-back | Existing success or busy/transport error |
| Card Ask on a board session, `lib/foreman/card_messages.ex:47` | Pending card, planning conversation/window identity, current source lifecycle, box checks | Only entered records the question. Other results retain the existing error outcome |
| Card Ask on an external waiting card, `lib/foreman/card_messages.ex:62` | Pending card, pane/PID identity, Pi process check when applicable, lifecycle and box checks | Same as board Ask |
| Other Card Ask, `lib/foreman/card_messages.ex:70` | Registered source, target pane, Pi process check, lifecycle and box checks | Same as board Ask |
| Coordinator broadcast and named notes, `lib/foreman/coordinator_note.ex:73` | Live recipient, duplicate pane suppression for broadcast, source lifecycle, Pi identity and box checks | Existing delivered/skipped list or named-note success/error |
| Close-out nag, `lib/foreman/close_out_nags.ex:25` | Existing owner and schedule; default `CoordinatorNote.send_to/2` now uses the guarded sender | Existing delivered/skipped record and existing schedule rules |
| Relaunch and answer notes, `lib/foreman/session_resume.ex:353,370` | Existing coordinator routing and resume rules; live delivery uses the guarded sender | Refused may queue as before. A typed-but-not-entered line returns a coordinator transport error and is not queued |
| Session-page Continue, `lib/foreman/session_pane.ex:138` | Usage-limit control, owned pane, correct client reader, empty box and read-back | Existing success, busy, or transport error |
| Board-card Continue, `lib/foreman/session_tmux.ex:444` | Window/conversation identity and running window, rechecked inside the lock; box checks | Entered returns `:ok`; all failures retain `:invalid_window` |
| External-card Continue, `lib/foreman/session_tmux.ex:116` | Pane, PID, and screen digest inside the lock; correct client reader and box checks | Entered returns `:ok`; all failures retain `:invalid_window` |
| Model pin and its following Continue, `lib/foreman/session_launch.ex:220,257` | Existing process/footer/model waits; each line takes its own lock and box checks | Existing success or partial-resume error. The lock is not held during either footer wait |
| Reply box, `lib/foreman/session_tmux.ex:182,188,322` | Existing identity, text validation, and idle-empty prompt checks; shared lock only | Existing outcomes unchanged. This is the approved exception to read-back typing |
| Question option/free-text answers, `lib/foreman/session_tmux.ex:160,169,395` | Existing identity, exact question/options, and free-text focus checks; shared lock only | Existing outcomes unchanged. No queue added |

The remaining raw `send-keys` literals are the guarded text batch and Enter at `lib/foreman/pane_typer.ex:101,75`, the locked Reply batch and Enter at `lib/foreman/session_tmux.ex:338,341`, and the locked option/free-text keys at `lib/foreman/session_tmux.ex:396,399`.

`SessionModelResume`, `SessionFallback`, and `QueuedNoteMonitor` reach the paths above and contain no direct keys. `ChatPrompt` and `QuestionPrompt` still validate their respective inputs. Launch command arguments are not pane typing and remain unchanged.

## Real-client proof

Only `tmux -L one-typer-scratch` was used for these runs. Claude Code 2.1.335 and Pi 1.0.0 ran at 120 by 70 in `/private/tmp/one-typer/claude` and `/private/tmp/one-typer/pi`. Pi used `--no-session --no-extensions --model openai-codex/gpt-6-astra`. Claude used `--setting-sources "" --strict-mcp-config`.

Ryan approved accepting the scratch workspace trust prompt on decision `261a42cd-d5cc-4e1d-b59e-92ddcb5360c5`. No production pane was captured or typed into.

`evidence/proof.exs:1` is the executable proof. Each log records the byte count, result, and every command. Captures before typing and before Enter are alongside the logs.

| Client | Short, 32 bytes | Long, 1900 bytes | Added text before Enter | Attempt with draft present |
| --- | --- | --- | --- | --- |
| Claude | entered, one Enter | entered, one Enter | not entered, no Enter | refused, no key |
| Pi | entered, one Enter | entered, one Enter | not entered, no Enter | refused, no key |

See `evidence/real-summary.log:1` and the eight `claude-*` and `pi-*` logs. The draft for the refusal run was the text left by the preceding mixed-input run. Both before/after captures compare byte-for-byte equal. No draft was erased. Both client PIDs were stopped, and only the scratch server was removed. `evidence/scratch-cleanup.log:1` confirms it is gone.

The Claude pace worked, so no long-text refusal fallback was needed. Unsupported or clipped boxes still fail closed. The known gap between a check and its next key remains.

## TDD and review

Failing-first logs include `red-entered.log`, `red-failed.log`, `red-idle.log`, `red-idle-enter.log`, `red-lock.log`, `red-empty.log`, `red-pacing.log`, `red-continue.log`, `red-card-continue.log`, `red-model-pin.log`, `red-message.log`, `red-note.log`, `red-ask.log`, `red-preflight.log`, `red-retry-mapping.log`, `red-before-type.log`, and `red-pi-identity.log`.

Reviews ran sequentially without subagents against the working diff, including new files. The brief forbids commits, so there is no committed three-dot diff. The reviewed patch is `evidence/review-diff.patch`.

- Standards: no open Critical or Important findings. Declared attempt machine, supervised test processes, generated machine document, and no UI or schema changes. Details in `evidence/review-standards.md`.
- Spec: fixed the retryable mapping for not entered, moved Continue's final identity checks inside the lock, and retained Pi identity checks. The status prerequisite is an approved deployment dependency, not a weakened check. Details in `evidence/review-spec.md`.
- Risk: 46 focused tests pass. In-memory mutations that remove the lock fail three tests. Removing equality fails two, including the suggestion-only case. The real-client runs prove the typing pace and refusal behavior. Details in `evidence/review-risk.md`, `mutation-lock.log`, `mutation-compare.log`, and `risk-proof.log`.

## Final gate

Every Mix run used the `one-typer` test partition, `/private/tmp/one-typer/`, and PATH without `.pi/agent/shims`. OTP is 29. This checkout has no `.tool-versions`. The isolated test database was created and migrated before the baseline.

- Baseline `mix test --max-cases 4`: 5 properties, 1695 tests, 27 failures.
- Final full run: **5 properties, 1741 tests, 27 failures** in `evidence/full-third.log:1`. Sorted failing names match exactly. `LC_ALL=C comm -3 base-failures.txt full-third-failures.txt` is empty, saved as `final-failures.comm`.
- Focused changed behavior and caller suites: **241 tests, 0 failures**, in `evidence/final-focused.log:1`. This command selects the changed Continue test from `SessionTmuxTest`; its 14 other tests are excluded only from this focused run. The full run includes them, including the pre-existing renamed-window failure.
- `mix compile --warnings-as-errors`, `mix format --check-formatted`, and `git diff --check`: pass.
- `mix precommit`: exit 1 at the existing hygiene error, `Repository hygiene failed: %{operator_path: 1}`. Its later steps were run separately. The unchanged hygiene scanner against the base Git objects gives identical output. `precommit.comm` is empty. The reproducible base scan is `evidence/base-hygiene.exs`.
- Python tests: **24 tests, OK**, in `evidence/python-tests.log:1`.
- CoordinatorIntegrationTest and CLITransportTest isolated retries: 2 and 9 tests, both passing. PaneEnvironmentTest failed on some intermediate runs and alone. Loading the base versions of the affected transport modules reproduced the same failure. It passed in the final full run. No failure was filtered from the final comparison.

## Open items

1. Land the fm-w7e session-status prerequisite before deployment, as approved above.
2. The original 27 suite failures and one hygiene finding remain. This is not an all-green repository gate.
3. The board overlay independently moved this ticket to `pr_open` and then `merged` through observed events for PR 41 during this build. This worktree still has no new commit. The coordinator should check that association; I did not change it. The best-effort `foreman report` call was refused with exit 3 because the stage is already `merged`. I did not retry or fabricate stage events. This report file is saved at the requested path.

No implementation findings remain open. No live-board or browser proof was attempted. The real typing proof used scratch clients only.
