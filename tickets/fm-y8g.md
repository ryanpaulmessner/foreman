---
id: fm-y8g
title: "A CLI that tells the truth: named results, hints, exit codes and help"
type: epic
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: null
close_reason: null
---

Spec: `docs/specs/cli-truth.md` (approved by Ryan 2026-12-02, card d6d8f0f2). Design pack: `docs/specs/cli-truth.design.md`. Model check: https://claude.ai/artifact/7amPHiyWqeRxh5c7WoSKvF. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, group C).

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

## Ask-first boundaries

- Any change to the receipt table, the spool table or the board's `/api/commands` contract.
- Any new request id made after a timeout.
- A total budget above 40 s for any command.
- Running `deploy/board-update --cli` or a restart of the live board. The CLI install is a chore card for Ryan.
- Changing the exit code of a group B or group C command, or of a ticket-file command (`new`, `update`, `close`, `check`, and `show` / `ls` without `--overlay`).
- Making a parser refuse a flag that it accepts today.
