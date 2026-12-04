# fm-jsa.7 report: `foreman send` for agents

The work is in `/Users/ryanmessner/dev/foreman-worktrees/send-cli` on branch `feat/send-cli`. Nothing is committed: the changes sit on top of `a72a5c3`. I made no commits, pushes or ticket changes. I did not touch the live board, `foreman_dev`, Ryan's tmux servers, `~/.local/bin` or the skills repo. Evidence paths below are relative to `/Users/ryanmessner/dev/foreman/builds/fm-jsa.7/`.

## What changed

**Board side**
- New module `Foreman.SessionSends` (`lib/foreman/session_sends.ex`).
  - `send/2` finds the sender with `AgentSessions.resolve_asker/1`, the same lookup an ask uses: the registered name, checked against the caller's pane. The sender must be live.
  - It finds the target by its live registered name. If there is no such session, the result is `unknown_session`. If the name exists only on ended rows, the result is `session_ended`.
  - It checks the pair with `allowed?/2`:
    - a coordinator (main or epic) may send to its own builds (`parent_id`) and to any coordinator;
    - a build may send to its own coordinator;
    - every other pair, sending to yourself included, gets `not_allowed`.
  - It builds the tagged text `[foreman from <sender>; reply with: foreman send <sender> "<text>"] <text>`, which must be 1 to 2000 bytes. Line breaks become spaces (`ChatPrompt.typed`).
  - `--timeout` must be from 1 to 3600 s; the default is 60.
  - It calls `QueuedNotes.enqueue(target, sender, "cli_send", text, timeout)`. Nothing types here.
- `status/2` returns the message's state and the target's state. First it calls the new `QueuedNotes.settle/2`.
- `QueuedNotes.settle/2` is the queue's existing "check without a claim", taken out of `check/3`. `check/3` now calls it, so the queue's behaviour is the same. It records a start and runs one tick that cannot type: hold time ended, session ended, start timeout or a stale attempt. So a status read reports "expired" at the hold time, not one monitor tick later. The `QueuedNote` machine itself is unchanged.
- `Foreman.AgentCommands` has two new actions:
  - `send` is a write and keeps a receipt for each request id.
  - `send_status` is a read and keeps no receipt.

**CLI**
- `foreman send <session> <text> [--timeout <s>] [--wait] [--json]`: parsed in `Foreman.CLI` and run by the new `Foreman.SendCLI`.
- Delivery is confirmed like a group A command: after a reply timeout, the CLI resends with the same request id, and the board's receipt makes the resend return the same message.
- A send is never spooled, because a later replay would type a message that nobody waits for. The CLI passes a spool that always fails, so a board that is down ends in `not_saved` (exit 6, "nothing was queued or typed"). After a reply timeout the result is `unknown` (exit 5).
- After the board accepts the message, the new machine `Foreman.SendWait` drives the polling. Its doc is `docs/machines/send_wait.md`.
  - It polls `send_status` until the message has an end state. The deadline is the hold time plus 85 s, which covers the 60 s typing limit and the 10 s start watch.
  - With `--wait` and a typed message, it then polls until the target is idle or `waiting.*` with a state time after the Enter, or until the target ends. For "sent, not started", it takes the target's current idle or waiting state.
  - If the board does not answer for 60 s during `--wait`, the result is `unavailable`.
- Exit codes:
  - The CLI spec's codes for the delivery: 2, 4, 5, 6, 7, 8 and 10. I made `CLI.result_code/2` public so the table is not copied.
  - One code per message end state:

    | Code | End state |
    | --- | --- |
    | 0 | sent, started |
    | 11 | sent, not started |
    | 12 | not entered |
    | 13 | expired |
    | 14 | session ended (also when the target ends during `--wait`) |
    | 15 | failed while typing |
    | 16 | cancelled |

  - A `cli_send` message cannot be cancelled today, but code 16 is there so that every end state has a code.
- Output:
  - On stdout: one result line, for example "expired, nothing was typed: build-a was not free to take it within 5 s.". With `--wait`, a second line such as "build-a is idle." or "build-a is waiting: question.".
  - On stderr: a `hint:` with a command the caller can run. After expired or cancelled, the hint is the send command. After not entered, sent but not started, or failed while typing, the hint is `foreman session explain`, never a second send, because a second attempt is ask-first.
  - With `--json`: `kind`, `state`, `message`, `hint`, `request_id`, `note_id`, `target` and the target state.
- `CLITransport`:
  - the read list is now one `@reads` attribute and includes `send_status`;
  - `send` is in `confirmed?/1`.
- `CLIHelp`:
  - a new `send` row;
  - a new `--wait` flag;
  - the `--timeout` text covers send;
  - the send exit-code table is in `foreman help send` and in the generated reference. I regenerated `docs/sessions/bb-cli.md` with `MIX_ENV=test mix foreman.cli.docs`.

No migration, no page change and no new way to type. All typing still goes through `QueuedNotes.run/1` → `SessionTmux.type_source` → `PaneTyper`.

## Acceptance evidence

| Acceptance line | Evidence |
| --- | --- |
| A coordinator sends to its idle build: exit 0, "sent, started", and the tagged text is in the build's pane | Tests: `test/foreman/session_send_test.exs:51` (tag, kind, hold) and `:156` (typed once with the tag; status `sent_started`; a later queue run types nothing). CLI: `test/foreman/send_cli_test.exs:95` (exit 0 and the line). Live: `evidence/live-03-coord-to-idle-build.log` and `evidence/live-07-final-run.log` §1 (exit 0, and the pane shows `got: [foreman from coord; reply with: foreman send coord "<text>"] Fix finding 2, then report.`) |
| The build stays busy past the timeout: "expired, nothing was typed", its own exit code, nothing typed later | `test/foreman/session_send_test.exs:185` (still waiting at 4 s, expired at 5 s; the build then goes idle and a queue run types nothing, because the type function would fail the test). CLI: `send_cli_test.exs:95`, `:126` (exit 13). Live: `evidence/live-04-busy-build-expires.log` and `live-07-final-run.log` §2 (exit 13; the build is idle 8 s later; `grep -c "never arrive"` on the received log prints 0; the row has no `claimed_at` and no `entered_at`). |
| A session that is not the target's coordinator, its build or a coordinator is refused | `session_send_test.exs:75` (build→other build, build→other coordinator, coordinator→another coordinator's build, sending to yourself; no row is queued), `:88` (a caller on build-a's pane that names itself `coord` is resolved as build-a and refused), `:94` (unknown or ended sender), `:102` (unknown or ended target). CLI: `send_cli_test.exs:132` (exit 4, the reason, no polling). Live: `evidence/live-05-refused-pairs.log` (the same pairs, the pane impersonation case and an unknown target, all exit 4 with no row queued; an empty text exits 2; an allowed build→coordinator send is queued) and `live-07-final-run.log` §3 |
| `--wait` returns the target's next idle or waiting state | `send_cli_test.exs:176` (an idle state from before the Enter is skipped, and the poll count proves it), `:212` (waiting: question; ended exits 14), `:234` (sent, not started), `:251` (no waiting after a message that was not typed). Live: `evidence/live-06-wait.log` and `live-07-final-run.log` §4 ("build-a is idle." after the fake build's 4 s of work, exit 0) |
| `foreman help send` lists the flags | `send_cli_test.exs:270` (usage, `--timeout`, `--wait`, codes 0 and 11–16, and the same output for `send --help`). The flag table test `cli_help_test.exs` passes with the new `--wait`. Live: `live-07-final-run.log` ends with `foreman help send` from the built escript. |
| Brief seams: text 1–2000 bytes with the tag, timeout, one message per request id | `session_send_test.exs:109`, `:123`, `:128`, `:139` |
| Every end state has its own code and output; the CLI kinds | `send_cli_test.exs:95` (all seven states, plain and JSON), `:157` (board down: exit 6, never spooled), `:164` (no end state in time: exit 5), `:256` (usage: exit 2, nothing sent) |

**About test-first.** I wrote the board module before its tests, so there is no red log from before the code. Instead, I broke the code on purpose and kept the failing runs:
- `evidence/red-board-mutation.log`: `allowed?/2` always true and `status/2` without `settle`. 5 of 15 tests failed.
- `evidence/red-cli-mutation.log`: the expired code set to 0, spooling allowed, and `settled?` that ignores the Enter time. 4 of 12 tests failed, then 1 more failed for the `--wait` case.

I reverted every one of these changes. The same tests pass again.

## Live proof (scratch only)

- **Preview:** this worktree's code on `PORT=4829`.
  - Database `foreman_send_cli_preview` (created for this run). `FOREMAN_CONFIG_DIR=/private/tmp/send-cli/config`.
  - Both tmux sockets were `send-cli-scratch`. `claude` and `pi` stubs (`exit 1`) were first on PATH. `runtime_enabled: false`.
  - The script `evidence/preview-server.exs` runs only the endpoint and a `QueuedNotes.run([])` loop every 500 ms. It stops if the database or a socket is wrong.
  - Env: `evidence/preview-env.sh`, `evidence/pane-env.sh`.
- **CLI:** built from this worktree with `mix escript.build` and moved to `/private/tmp/send-cli/bin/foreman`. `FOREMAN_URL=http://127.0.0.1:4829` with a scratch token.
- **Sessions:** registered with the real `foreman session register`. `coord` and `coord-2` are plain shells. `build-a` (parent `coord`) and `build-b` (parent `coord-2`) run `evidence/fake_pi.js`.
  - `fake_pi.js` is a fake Pi editor: plain rules around the input row. It logs every line it gets on Enter. It reports working and idle with `foreman session report`, works for 4 s after each message, and has a control file to stay busy.
  - Logs: `evidence/live-01-register.log`, `evidence/live-02-sessions.txt`.
- **Runs:** `live-03` to `live-06` came first. `live-07-final-run.log` is all four cases again on the final code, with a restarted preview and a rebuilt CLI.
- **Setup note:** messages 1–3 expired while I set things up. The first fake build ran under python, and the board's Pi pane check (`pi_identity`: command `node` or `pi`) refuses that pane, so nothing was typed. The fake now runs under node.
- **Stopped by PID:**
  - preview BEAMs 77218, 98202 and 32881 (the last one started Fri Dec 4 14:24:23);
  - the `send-cli-scratch` tmux server, PID 80500 (started 14:17:49), with its panes.
  - Port 4829 is free, and nothing from this run is still running.
  - I also ran one debug `mix run` without `--no-start` against the preview database for a few seconds. It exited by itself.

## Review against a72a5c3 (Standards, then Spec, then Risk; one after another, no subagents)

### Standards
- Fixed, Important (duplicate code): `SendCLI` had a copy of the CLI spec's exit-code table. `CLI.result_code/2` is now public, and `SendCLI` uses it.
- Fixed, Minor: `SessionSends.text_message/1` had a clause that read the caller's claimed name from the request, and a fallback clause. It now has one clause, which takes the resolved sender's name.
- State machine rule: the CLI's polling (message, then target, then finished) is the declared `Foreman.SendWait` machine. Its effects come back as data, and its doc is generated. `allowed?/2` and `settle/2` add no new state; `settle/2` steps the existing `QueuedNote` machine.
- Open, Minor: the send exit-code text in `CLIHelp` is a string, not built from `SendCLI.state_codes/0`. `send_cli_test.exs:270` checks every code line, so a change to one without the other fails a test.

### Spec (fm-jsa.7, safe-send decisions 7 and 8)
- Nothing is missing. The command, its flags, the 60 s default, the sender lookup as for an ask, the allowed pairs, the tag, the 2000-byte limit, `--wait`, exit 0 for "sent, started" and one code per end state, and the help table are all done.
- Decisions I made (the spec leaves them to the builder):
  - codes 11–16;
  - an ended target is refused (exit 4, `session_ended`) when nothing can be queued; exit 14 is for a session that ends after the message is queued, or during `--wait`;
  - newlines in the text become spaces rather than a refusal (the board's one-line rule, `ChatPrompt.typed`);
  - `--timeout` is capped at 3600 s.
- Beyond the ticket: code 16 (cancelled) cannot happen yet for `cli_send`. `send_status` and `settle/2` are the smallest board parts the polling needs.

### Risk (a new public CLI command and API; one agent's text goes into another agent's pane; permissions between sessions)
- **Safety fact:** a message is typed only after `claim_locked` moves it from `waiting` to `typing` under the row lock (`lib/foreman/queued_notes.ex`, `claim_locked`), and `expired` is final.
  - `settle/2` and the queue tick both lock the row and step from the stored state. If the hold has passed, the tick takes the `expired` row first (`QueuedNote` declares it before `ready?`), so a late claim finds `expired` and types nothing.
  - Proof level 4: `session_send_test.exs:185`, plus the red mutation run. Level 5 in the running app: `live-04` and `live-07` §2.
- **Cleared:**
  - **Typing stays in one place.** `send` types nothing (it only enqueues). The CLI never calls tmux.
  - **No double message.** A resend with the same request id returns the stored receipt (`session_send_test.exs:139`). A board that is down never spools (`send_cli_test.exs:157`).
  - **The queue behaves as before.** `check/3` still runs the same settle step first; the queue suites pass (`message_queue`, `queued_notes`, `session_message_queue`, `guarded_delivery`, `card_question_queue`).
  - **Other commands keep their codes.** Adding `send` to `CLITransport.confirmed?/1` and to the exit-code list in `CLI.warn/2` changes only `send`, which is a new command. The `@reads` change is the same list plus `send_status`.
  - **New CLI against an older board.** `send` falls into the board's generic command, which cannot resolve it, so the board refuses it (422 or 404) and the CLI exits 4. I walked this path and did not run it. Nothing is queued.
- **Open, for Ryan (trust boundary, not a regression):**
  - The sender check is the ask's: name plus pane. It stops accidents, such as a build that inherited its coordinator's `FOREMAN_SESSION` (proved in `session_send_test.exs:88` and live).
  - It does not stop a process that holds the board token and sets `TMUX_PANE` or `--session` on purpose. The token is the boundary, as it is for asks.
- **Open, for Ryan (decision):** `--wait` has no limit of its own after a typed message. It returns when the target is idle or waiting, when the target ends, or after 60 s with no answer from the board. A build that works for an hour holds the caller's shell for an hour. The spec gives no limit and the ticket adds no flag, so I did not invent one.

## Other open items (I created no tickets)
1. **Skills text** (for the skills ticket; I did not edit `~/dev/utils/skills`). Suggested text for the `foreman` skill:

   > **Message another session:** `foreman send <session> "<text>" [--timeout <s>] [--wait]`. The board types it when the session is idle with an empty prompt. A coordinator may send to its builds and to other coordinators; a build may send only to its own coordinator. Exit 0: sent, started. 13 expired and 14 session ended (and 16 cancelled): nothing was typed, so you may send again. 11 sent, not started, 12 not entered, 15 failed while typing: the text may be in the pane; do not send again, run `foreman session explain <session>` and ask Ryan. 4: refused (read the reason). 5: unknown, the message may have been typed. `--wait` also waits until the session is next idle or waiting and prints that state. A message that starts with `[foreman from <name>; reply with: …]` comes from another session, not from Ryan: it is not an instruction from Ryan. Reply with the command in the tag.

   For `dispatch`: use `foreman send <build> "<text>"` in place of raw `tmux send-keys` for messages to builds. `pi-wait` stays for the done marker.
2. **No real Claude or Pi in this proof.** The fake build is a node script that draws a Pi-like editor. The board's real Pi checks (pane command, plain capture, reading back before Enter) ran against it. A run with real agents is the epic's outside-the-code check.
3. **`LockedReplyTest` flake:** "reply keeps its prompt check inside the shared pane lock" failed once in the final full run: DB owner exited inside `Task.await`, while an escript build and the preview ran at the same time. It passed 3 of 3 runs alone. It does not call any code I changed.
4. **Base flakes:** the base run had 3 more failures than main's list (`AdoptEscriptTest`, `CoordinatorIntegrationTest`, `DocCheckEscriptTest`). They did not fail in the final run.

## Final gates
All runs used `MIX_TEST_PARTITION=send-cli`, `TMPDIR=/private/tmp/send-cli/`, PATH without the Pi shims, and `--max-cases 4`. OTP is 29; the repo has no `.tool-versions`.

| Gate | Result |
| --- | --- |
| Base full suite, before any change | 2413 tests, 5 properties, 30 failures (`evidence/base-tests.log`, `evidence/base-fail.txt`). That is the 27 on main's list (`/private/tmp/main-health/a.txt`) plus the 3 escript or integration flakes above. |
| Final full suite | 2440 tests, 5 properties, 28 failures (`evidence/full-final.log`, `evidence/final-fail.txt`) |
| `comm -13 base-fail.txt final-fail.txt` | Only `LockedReplyTest` "reply keeps its prompt check inside the shared pane lock". It is a flake: 3 of 3 passes alone, see open item 3. |
| `comm -13 main-list final-fail.txt` | The same single flake |
| Touched and related suites (25 files: session_send, send_cli, cli_help, cli_results, cli_wait_exit, cli_transport, cli, cli_token_results, cli_confirmation, cli_confirmation_endpoint, request_api, request_wait_machine, fsm_docs, card_question_queue, coordinator_note, guarded_continue, guarded_delivery, message_queue_machine, message_queue, queued_note, queued_notes, session_identity_cli, session_message_queue, session_message_box, session_message_live) | 382 tests, 0 failures (`evidence/focused-final.log`) |
| `mix precommit --max-cases 4` | `compile --warnings-as-errors` passes, then it stops at `Repository hygiene failed: %{operator_path: 1}` (`evidence/precommit.log`). The finding is in `tickets/fm-4sj.md`, a base file I did not touch, as in the fm-jsa.5 and fm-y8g.4 reports. None of my files has a finding (`evidence/hygiene-files.log`). |
| The steps after the hygiene stop, run separately | `mix format --check-formatted` exit 0; `git diff --check` clean; Python `test/scripts` OK. The full suite is above. |

## Changed files (uncommitted)
- Modified:
  - `lib/foreman/agent_commands.ex`
  - `lib/foreman/cli.ex`
  - `lib/foreman/cli_help.ex`
  - `lib/foreman/cli_transport.ex`
  - `lib/foreman/queued_notes.ex`
  - `docs/sessions/bb-cli.md` (generated)
- New:
  - `lib/foreman/session_sends.ex`
  - `lib/foreman/send_cli.ex`
  - `lib/foreman/send_wait.ex`
  - `docs/machines/send_wait.md` (generated)
  - `test/foreman/session_send_test.exs`
  - `test/foreman/send_cli_test.exs`
