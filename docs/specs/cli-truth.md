# A CLI that tells the truth

Status: approved by Ryan on 2026-12-02 (card d6d8f0f2). Draft epic: `draft:cli-truth` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, group C. Spec 1 of 5 from the herdr comparison.

## Goal

Each `foreman` command that talks to the board ends with one of a small set of named results, and each result says what the board did, what the caller can do next, and has its own exit code.

## Why

Agents ask the same question two to five times because the CLI prints "not saved" when the board saved the card. Ryan then gets duplicate cards, and a refusal (for example `try_it_missing`) is hidden behind "unavailable". On 2026-12-02 three writes in a row printed "foreman and spool unavailable; event not saved" and all three were saved. A missing token, a slow reply and a board that is down print the same words, so an agent cannot know if a retry is safe.

Success for Ryan: no duplicate card that comes from a CLI message, and when a command fails the output names the cause and the next command.

## Non-goals

- The cause of the slow replies (machine load, Postgres connections held by previews). That is ticket fm-hwc and stays there.
- A change to the spool design or to the board's receipt table.
- An agent manual inside the binary (`--skill`). The house skills stay the manual.
- New CLI features (`foreman requests`, a close-out command, a lesson command).
- Moving the token exports to a file that non-interactive shells read. That is Ryan's shell config.
- Anti-goal: a retry that can make a second card. If the work makes the CLI "more reliable" by sending a new request after a timeout, it has failed.

## Decisions

1. **Result kinds (agent call).** Every board command ends with exactly one kind:

   | Kind | Meaning | What the caller does |
   |---|---|---|
   | `saved` | The board accepted the command. | Continue. For an ask, wait on the id. |
   | `refused` | The board answered and said no. The reason code and the board's fields (stage, next command, missing, standing answer) are in the output. | Fix the cause. Do not resend unchanged. |
   | `out_of_order` | A stage claim came in the wrong order (today's exit 3). | Run the printed next command. |
   | `queued` | The board did not get the command. A copy is in the spool, and the board runs it later. | Continue. For an ask, wait on the id. |
   | `unknown` | The command was sent and no answer came in time. The board has it or will get it from the spool. | Never ask again. Run `foreman wait <id>`. |
   | `not_saved` | The command did not reach the board and the spool write failed. Nothing exists. | Safe to run again. |
   | `token_missing` | No token path, or the token file cannot be read. The message names `FOREMAN_TOKEN_FILE`, never its content, and says if the write was queued. | Run through an interactive shell. |
   | `token_rejected` | The board answered 401 or 403. The message says if the write was queued. | Stop and report. |
   | `too_large` | The board answered 413. | Send less. |
   | `unavailable` | A read (`show`, `ls`, `wait`) or a not-queued command (decision 4, group C) got no answer. Nothing is queued. | Safe to run again. |
   | `usage` | The command line is wrong. | Read `foreman help <command>`. |

   "Not saved" is printed only for `not_saved`. Today a failed read prints "foreman unavailable; read was not queued" as a refusal; it becomes `unavailable`. A 401, 403 or 413 answer keeps today's spool behaviour (the write is queued when the spool works); only the kind, the message and the code change. A video the board cannot accept stays a `refused` result with the board's reason (`invalid_video`); `too_large` is only for a 413 answer.

2. **Output shape (agent call).** With `--json`, every result that is not `saved` has `kind`, `message`, `hint` and, for writes, `request_id`. Without `--json`, the CLI prints `error: <message>` and `hint: <next command>` on stderr and keeps stdout for the id or the result. The hint always names a command the caller can run. The old `warning` key stays in the JSON for one release with the same text as `message`, so current skills do not break.

3. **Confirm after a timeout (agent call).** The board stores one receipt for each request id it ran and returns the stored result when the same request arrives again. So after a reply timeout on a confirmed command (decision 4, group A), the CLI sends the same request with the same request id again, until it gets an answer or its time budget ends. It never makes a new request id. When the budget ends without an answer, the CLI also writes the request to the spool (a replay of a request the board already has does nothing) and ends with `unknown`. The board keeps no receipt for a 404 or a 503 answer; a resend of those runs the command again, which is safe because the command changed nothing.

4. **Command groups and time budgets (agent call).**

   | Group | Commands | Reply limit | Confirmed by resend | Queued in the spool | Exit codes |
   |---|---|---|---|---|---|
   | A. Confirmed | `ask` (all kinds but `session_waiting`), `ask update`, `withdraw`, `card-reply`, `answer`, `epic` events | 40 s total budget | Yes | Yes | New (decision 6) |
   | B. Best-effort | Ticket stage events (`dispatch`, `progress`, `report`, `review`, `changes`, `commit`, `abandon`, `revive`), `attach`, `detach` | 2 s, as today | No | Yes, as today | As today (0, or 3 for out of order) |
   | C. Not queued | `session register`, `ask session_waiting`, `note`, `session capture`, the session hook, `coordinator` | As today | No | No, as today | As today |
   | Reads | `show --overlay`, `ls --overlay`, `wait` | As today | No | No | `wait`: new. Others: as today |

   The 40 s budget is a little more than the board's own 35 s limit for one command, so the last resend can still get the stored result. No command gets a longer budget for a video. Groups B and C get the new kinds, messages and hints in their output, but their exit codes do not change, so current callers do not break. The `foreman-send` script in the skills repo (5 s cap, always 0) is not changed.

5. **Delivery state table (agent call).** The delivery machine changes from three states to four.

   | State | Event | Next state | Reply |
   |---|---|---|---|
   | sending | accepted | finished | `saved` |
   | sending | refused | finished | `refused` (or `token_rejected`, `too_large`) |
   | sending | conflict | finished | `out_of_order` |
   | sending | not sent (no connection, no token) | spooling | none |
   | sending | timed out, best-effort command | spooling | none |
   | sending | timed out, confirmed command | confirming | none |
   | confirming | accepted, refused, conflict | finished | same as from sending |
   | confirming | budget ended | spooling (reached) | none |
   | spooling | spool write ok, board never reached | finished | `queued` (`token_missing` with "queued" when the cause was the token) |
   | spooling | spool write ok, board was reached | finished | `unknown` |
   | spooling | spool write failed, board never reached | finished | `not_saved` (`token_missing` with "not queued" when the cause was the token) |
   | spooling | spool write failed, board was reached | finished | `unknown` |

   Group C commands and reads skip the spooling state: no answer ends in finished with `unavailable`.

   "Not sent" means a connect failure or a missing token: no request bytes left the CLI. Any failure after the request went out (a reply timeout, a closed connection, a 5xx answer) counts as "timed out", because the board can have the request.

   Rules:
   - R1. `not_saved` is replied only when no request reached the board and the spool write failed.
   - R2. After a reply timeout, the reply is never `not_saved`.
   - R3. When the board answers with a refusal, the caller gets `refused` with the board's reason, never `unknown`, `queued` or `not_saved`.
   - R4. One delivery uses one request id from start to end.
   - R5. Every delivery finishes within its budget.

6. **Exit codes (user: "Yes, non-zero", card ff75ac29, 2026-12-02; the code numbers are an agent call).** `ask` and `wait` stop returning 0 for every result.

   | Code | Result |
   |---|---|
   | 0 | `saved`, `queued`; for `wait`: a final state (answered, done, declined, withdrawn, wrong question, failed, superseded). With `--any`: one of the ids has a final state. |
   | 2 | `usage` |
   | 3 | `out_of_order` (today `ask` hides this behind exit 0) |
   | 4 | `refused`; for `wait`: the id is still not found after the 60 s in decision 7 |
   | 5 | `unknown` |
   | 6 | `not_saved` |
   | 7 | `token_missing`, `token_rejected` |
   | 8 | `too_large` |
   | 9 | `wait` only: still pending at the timeout |
   | 10 | `unavailable`; for `wait`: no poll got an answer before the timeout |

   The codes apply to group A commands and to `wait`. A declined card is a final answer, so `wait` exits 0 for it; the agent reads `state`. Codes do not change after release.

7. **Unknown ask and wait (agent call).** `foreman wait <id>` for an id the board does not have yet says `not_found_yet` for the first 60 s of that `wait` call and keeps polling, because a queued or unknown ask can land late. Today it stops with `not_found`.

8. **Help from one command table (agent call).** `foreman help`, `foreman help <command>` and `foreman <command> --help` print usage from one table of commands and flags. The table covers every command of every parser (board commands, ticket-file commands, `doc`, `adopt`, `answer`, `coordinator`). A test fails when a parser accepts a flag the table does not list, or the table lists a flag no parser accepts. The parsers stay as lenient as today: the table does not make a flag that passes today fail. `docs/sessions/bb-cli.md` gets a generated command reference section. A test fails when that section is stale. `foreman help --check <file>…` reads Markdown files, finds each `foreman …` example in backticks or code blocks, and fails with the file and line of each unknown command or flag. The foreman repo runs it on its own docs in the test suite. Wiring it into the skills repo's checks is one follow-up ticket in that repo.

9. **Skills (agent call).** The `foreman` and `dispatch` skills change in the same work: the outcome table lists the kinds and codes, and the rule "after `unknown` or `queued`, wait on the id; never ask again" replaces today's text. This is a change in the skills repo and is committed there.

10. **Tickets this replaces (agent call).** fm-nqk, fm-ua3.14, fm-ua3.16, fm-vg2, fm-ua3.8, and acceptance item 2 of fm-hwc. They close when the matching acceptance check passes.

## Acceptance checks

Baseline for each: today's output, recorded in the tickets above.

- [ ] A board that answers an ask after 5 s: the CLI prints the request id and ends `saved`. Baseline: "event not saved". One card exists.
- [ ] A board that saves an ask and never answers inside the budget: the CLI ends `unknown` with the hint `foreman wait <id>`, and `foreman wait <id>` then returns the pending card. One card exists after the spool replay.
- [ ] Board down, Postgres up: `queued`. After the board starts, one card exists.
- [ ] Board down, Postgres down: `not_saved`. No card exists after both start.
- [ ] No token in the environment, board up: `token_missing`, the message names `FOREMAN_TOKEN_FILE`. Baseline: "foreman unavailable".
- [ ] Board answers 401: `token_rejected`. Board answers 413: `too_large`.
- [ ] A push ask the board refuses with `try_it_missing` while the board is slow: the caller gets `refused` and the reason. Baseline: "unavailable".
- [ ] `ask review_ui` with a 6 MB video on a loaded machine: the card exists and the CLI ends `saved` or `unknown`, never `not_saved`.
- [ ] `foreman report` and `foreman commit` on a board that does not answer: the exit code is the same as today.
- [ ] `foreman session register` with no board: `unavailable`, nothing in the spool.
- [ ] `foreman progress` on a slow board still returns within the old limit, with exit 0.
- [ ] For a group A command and for `wait`, each kind in decision 1 gives the exit code in decision 6.
- [ ] `foreman help ask` lists every flag the parser accepts for `ask`, and the generated reference test fails when a flag is added without it.
- [ ] `foreman help --check` on a file with `foreman ask review_ui --no-such-flag` fails and names the file and line.
- [ ] From outside the code: on the live board, with the machine under load (load average above 10), 20 asks in a row from a script produce 20 cards, no duplicate, and no `not_saved`.
- [ ] The model check of the delivery table holds R1 to R5.

## Verification plan

- Seam 1 (existing): the transport tests, with a fake board that delays, drops or refuses, and a fake spool. One test per row of the delivery table and per kind.
- Seam 2 (existing): the delivery machine's own tests and its generated doc in `docs/machines/`.
- Seam 3 (existing): the CLI tests, for stdout, stderr, JSON shape and exit code per kind.
- Seam 4 (new, small): a test for the help table against the parser, and for `help --check`.
- Outside check: the 20-ask script against a scratch board in a worktree, with an injected reply delay; then once against the live board after the CLI install.
- Gate: `mix precommit` in the worktree.

## Ask-first boundaries

- Any change to the receipt table, the spool table or the board's `/api/commands` contract.
- Any new request id made after a timeout.
- A total budget above 40 s for any command.
- Running `deploy/board-update --cli` or a restart of the live board. The CLI install is a chore card for Ryan.
- Changing the exit code of a group B or group C command, or of a ticket-file command (`new`, `update`, `close`, `check`, and `show` / `ls` without `--overlay`).
- Making a parser refuse a flag that it accepts today.

## Left to the builder

- The wording of each message and hint, in simple technical English, with the next command in each hint.
- How often the CLI resends inside the budget.
- How the command table is declared in code.
- The human-readable layout of `foreman help`.
