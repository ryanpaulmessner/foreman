# fm-y8g.6 report: the ask proof script and the scratch run

Worktree `ask-proof`, branch `check/ask-proof`, base `818ad5ac8d0830e746f7db5b0e259dabcb986063`.
Uncommitted. No commits, pushes, CLI installs or live-board runs. Evidence is in
`builds/fm-y8g.6/evidence/`.

## Result

On a scratch board that holds every write reply for 5 s after saving it, the script sent 20
`foreman ask decision` calls in a row: **20 asks, 20 cards, 0 duplicates, 0 `not_saved`, 0
`unavailable`**. All 20 ended `saved` with exit 0 after 11.3–11.4 s, well past the old 2 s limit.
The case for each old failure passed (5 of 5). The script then withdrew all 23 cards it made (20 asks
plus the token-missing, token-rejected and video cases). I found one small CLI bug and fixed it with a
test (below).

```text
PASS ask-proof 20261207-183200-1f90a7: 20 asks, 20 cards, 0 duplicates, 0 not_saved, 0 unavailable; 20 replies after the old 2 s limit; kinds {'saved': 20}; replies 11.33-11.38 s; cases 5/5 ok; withdrew 23, still pending 0
```

Files: `scratch-run.out` (summary line and JSON), `scratch-run.err` (run log),
`ask-proof-20261207-183200-1f90a7.json` (full result) and `.log`, and `scratch-db-check.txt`. That last
file is my own read-only SELECT on the scratch database: 20 cards with 20 distinct questions for the
asks, and 20 `ask` audit events.

## What I built

- `tools/ask-proof.py` (Python stdlib, like the other `tools/*.py`). It has two commands:
  - `run --url --token-file --database-url --ticket [--count 20] [--foreman PATH] [--out DIR] [--cases --video F --image F] [--keep] [--allow-live] [--project KEY]`
  - `cleanup --results FILE`

  `run` sends the asks one at a time. Each question carries a run marker. The CLI gets a clean
  environment: only the given URL, token file and database, actor `pi`, session `ask-proof-<run>`, and
  no `TMUX_PANE`, so a card is never tied to the caller's pane. After the asks, the script waits up to
  90 s for any `queued` or `unknown` ask to land from the spool. It then counts this run's cards with
  one read-only `psql -X` SELECT on `approval_requests`, checks each id with `foreman wait <id>
  --timeout 1`, and withdraws every pending card of the run.

  It exits 1 when a count is wrong (`evidence/fail-exit/`: one refused ask gives FAIL, exit 1) and 2 on
  a usage error. Port 4747 is refused without `--allow-live`. `--database-url` is required because the
  CLI spool writes there too, so a queued ask lands on the board being measured and never on another
  one.
- `test/scripts/test_ask_proof.py`: 8 unit tests for the counts, the expected-card rule, the live-port
  guard and the clean environment. They run under `mix precommit`'s Python step.
- The reply delay, scratch boards only. `Foreman.ScratchReplyDelay` and one line in
  `ForemanWeb.AgentController.respond/2`. After the command has run (card saved, receipt written),
  the controller holds the reply of a write command for the configured time. Reads (`show`, `ls`,
  `wait`) and captures are not held. Spool replays do not go through the controller.
  `AgentCommands.write?/1` exposes the existing action list and is used by `execute/1` too, so
  behaviour is unchanged.

### How the delay switch is guarded

`config/runtime.exs` reads `FOREMAN_SCRATCH_REPLY_DELAY_MS` only in the dev environment. Even then,
`ScratchReplyDelay.ms/1` applies it only when the endpoint port is a number other than 4747 **and** the
Repo database is a name other than `foreman_dev`. The live board (`~/.config/foreman/board.sh`) runs dev
with no `PORT` and no `DATABASE_URL`, so on port 4747 against `foreman_dev`. Setting the variable there
by mistake does nothing.

Proof: `evidence/guard-proof.txt` evaluates the real config with the variable set. The live-like
environment gives `port=4747 database=foreman_dev delay_config=5000 applied_ms=0`. The scratch
environment gives `applied_ms=5000`. Unit test: `test/foreman/scratch_reply_delay_test.exs`. When the
variable is unset (the live board), `hold/0` returns after one `Application.get_env`.

## Bug found and fixed

Plain `foreman wait <id>` without `--json` printed an empty `error:` line and an empty `hint:` line on
stderr every time it read back a card, including `answered` and other final states. The cause: the card
JSON has its own `kind` field (`decision`, `review_ui`, …), and `diagnostics/1` read that as a result
kind. Agents run `foreman wait <id> --timeout 7200` without `--json`, so each successful wait looked like
an error.

- Test first: `test/foreman/cli_wait_exit_test.exs` "a found card prints no error lines…".
  `evidence/wait-stderr-red.log` shows the failure: left `"error: \nhint: \n"`.
- Fix (smallest): one clause in `lib/foreman/cli.ex`. A body with no `message` prints no diagnostics.
  Every non-saved result has a `message` (spec decision 2). Exit codes are unchanged.
- Real CLI against the scratch board after the fix: exit 0, 0 bytes on stderr
  (`evidence/wait-stderr-green.txt`).

## Cases for the old failures (final run, `ask-proof-20261207-183200-1f90a7.json`)

| Old failure | Case | Output | Card |
|---|---|---|---|
| fm-ua3.14, fm-nqk, fm-hwc: late reply printed "not saved" | the 20 asks, reply held 5 s | `saved`, exit 0, 11.33–11.38 s each; the CLI resent the same request id and got the stored result | 20 cards, 20 questions, 0 duplicates |
| fm-vg2: large `review_ui --video` dropped | `ask review_ui pf-1 --video media/walkthrough.webm` (6,406,569 bytes) `--image media/shot.png` | `saved`, exit 0, 11.43 s | 1 |
| fm-ua3.16: no token reads as "unavailable" | `FOREMAN_TOKEN_FILE` unset | `token_missing`, exit 7, "FOREMAN_TOKEN_FILE is unset or unreadable; command queued for replay", hint `zsh -i -c 'foreman ...'`, id printed | 1 (from the spool, as the message says) |
| fm-ua3.16: wrong token | token file with a wrong token (401) | `token_rejected`, exit 7, "board rejected the token; stop and report; command queued for replay", hint `foreman help` | 1 (from the spool) |
| fm-ua3.8, fm-nqk: refusal hidden, exit 0 | decision without What/Part of/Why now, slow board | `refused`, exit 4, error `card_unclear`, id printed | 0 |
| fm-nqk: push refusal hidden behind "unavailable" | `ask push pf-1 …` on a queued ticket, slow board | `refused`, exit 4, error `not_committed`, hint `foreman dispatch pf-1 --session <build-name> --window <window>` | 0 |

The script checks each case's kind and exit code. It also checks the truth rule: a card exists exactly
when the result says sent or queued (`expect_card`).

## Other runs (all in `evidence/`)

- `no-answer/`: board restarted with a 45 s hold, longer than the CLI's 40 s budget. 3 asks: each
  ended `unknown`, exit 5, after 38.8 s, message "command sent; no answer received; the board may have
  saved it", hint `foreman wait <id>`. `foreman wait` then returned the pending card for all 3. 3 cards,
  0 duplicates. (The "withdrew 0" in its summary came from an older count based on exit codes. The
  withdraws ended `unknown` but the database shows all 3 withdrawn. I fixed the count to read the
  database.)
- `aborted/`: not planned. During this run I ran `mix format` in the dev environment, which rebuilt
  `_build/dev` under OTP 29 while the scratch board ran OTP 27. The board then answered 500 for every
  write. 6 asks had ended `saved` before that; the other 14 asks and 4 case commands ended `unknown`
  (exit 5) in 0.8 s, none `not_saved`. After I restarted the board, the
  spool delivered them, and the database shows 23 cards for 23 distinct questions. `cleanup --results`
  withdrew all 23 (`aborted/cleanup.out`). I then made the scratch board use the same OTP 29 as the
  tests.
- `run1/`, `run2/`: two earlier full runs with older script versions. Both PASS, 20/20.
- `run3-suite-load/`: a full run while the full `mix test` suite ran (load 7.7 at start). PASS, 20/20.
  Here the token-missing spool write failed under load. The CLI said "command was not queued", and no
  card exists: the message was true.
- `run4-board-stopped-in-cleanup/`: PASS, 20/20. The scratch board got a SIGTERM I did not send during
  cleanup. Four withdraws ended `queued`, exit 0. After a restart the spool applied them, and
  `cleanup-after-restart.out` shows 0 pending.
- `final-script-smoke/`: 1 ask with the final script (the summary line now shows the load average).
  PASS.

## Live run (for the coordinator, after Ryan's `deploy/board-update --cli`)

Run it from an interactive shell (it needs `FOREMAN_TOKEN_FILE`) once `uptime` shows a load average
above 10. Use the installed CLI and a ticket that is open on the live board and not done:

```sh
python3 -B /Users/ryanmessner/dev/foreman-worktrees/ask-proof/tools/ask-proof.py run --allow-live \
  --url http://127.0.0.1:4747 \
  --token-file "$FOREMAN_TOKEN_FILE" \
  --database-url postgres://postgres:postgres@localhost/foreman_dev \
  --ticket fm-y8g.6 \
  --foreman ~/.local/bin/foreman \
  --out /Users/ryanmessner/dev/foreman/builds/fm-y8g.6/evidence/live
```

(After the branch is merged, use `tools/ask-proof.py` in `~/dev/foreman`; run Python there, never mix.)

- What it touches: 20 decision cards on fm-y8g.6, actor `pi`, session `ask-proof-<run>`, each question
  starting `ask-proof <run>`. On the live board they may show in Needs you, and may notify if
  `board.os_notifications` is on. At the end it withdraws them all. It reads `foreman_dev` with SELECT
  only. If the board does not answer, the CLI's own spool writes to `foreman_dev`, which is where the
  installed CLI spools by default.
- Pass: the first line starts `PASS` and the exit code is 0. The line shows the load average at the
  start. The JSON is `evidence/live/ask-proof-<run>.json`.
- Cleanup: automatic. If the summary says `still pending N`, or the run was stopped, run
  `python3 -B …/tools/ask-proof.py cleanup --results evidence/live/ask-proof-<run>.json`. It
  withdraws every pending card with this run's marker. A withdraw that ends `queued` lands when the
  board is back.
- Do not add `--cases` on the live board: the token cases put two more cards there through the spool.

## Close reasons (use after the live run passes; put the live JSON name in place of `<live>`)

- **fm-nqk**: "Fixed by fm-y8g: a late ask now ends saved (or unknown with `foreman wait <id>`), never 'not saved', and a refusal reaches the caller as refused with its reason and exit 4. Evidence: builds/fm-y8g.6/evidence/ask-proof-20261207-183200-1f90a7.json (replies held 5 s: 20 asks, 20 cards, 0 duplicates, 0 not_saved; a push refused not_committed came back refused, exit 4) and the live run under load <live>."
- **fm-ua3.14**: "An ask whose reply comes after the old 2 s limit now ends saved: 20 of 20 asks answered after 11 s ended saved with one card each (fm-y8g.6 ask-proof-20261207-183200-1f90a7); with no answer inside the 40 s budget it ends unknown with `foreman wait <id>` and one card (evidence/no-answer). Telemetry keeps its 2 s cap (fm-y8g.2 progress test). Live: <live>."
- **fm-ua3.16**: "No token now gives token_missing naming FOREMAN_TOKEN_FILE and a 401 gives token_rejected, both exit 7 and both saying whether the write was queued; board down is unchanged (queued). Evidence: fm-y8g.6 ask-proof-20261207-183200-1f90a7 cases token_missing and token_rejected, and the transport tests in test/foreman/cli_token_results_test.exs (fm-y8g.3). 413 is too_large (spec decision 1 renames payload_too_large); a 5xx on a write is unknown (decision 5)."
- **fm-vg2**: "ask review_ui with a 6,406,569-byte --video on a board that answered 5 s late ended saved, exit 0, and its card exists once (fm-y8g.6 ask-proof-20261207-183200-1f90a7, case review_ui_video); the fm-y8g.2 endpoint test covers a 6 MB video under CPU load. not_saved is printed only when nothing exists."
- **fm-ua3.8**: "foreman ask exits non-zero on refusal (refused = 4, with the request id: fm-y8g.6 cases card_unclear and not_committed) and prints the id for every result that has one. Spec decision 6 (Ryan, card ff75ac29) makes a queued ask exit 0 with its id, which replaces this ticket's 'non-zero for spooled'. The skill text is sk-tw7. The wait-JSON note is fixed: wait output escapes control characters (fm-y8g.6 evidence/wait-control-chars.txt)."
- **fm-hwc, acceptance item 2** ("event not saved" only when really not saved): "Ticked by fm-y8g: the delivery table rules R1/R2 are tested (fm-y8g.1, fm-y8g.2), and in the fm-y8g.6 scratch runs no late, unanswered or 500-answered ask printed not_saved: 20/20 saved with 5 s replies, 3/3 unknown with no answer, 14/14 asks unknown on a board answering 500, and every card exists once (evidence/ask-proof-20261207-183200-1f90a7.json, no-answer/, aborted/). Live: <live>."

## Verification

All Mix runs used this worktree, `MIX_TEST_PARTITION=ask-proof`, `TMPDIR=/private/tmp/ask-proof/`,
and PATH without the Pi shims. OTP 29; the repo has no `.tool-versions`. Only the isolated test
database was created and migrated, plus the scratch database `foreman_ask_proof_preview`.

```text
Base full suite (before changes):  6 properties, 2673 tests, 27 failures   evidence/base.log, base-failures
  comm against /private/tmp/main-health/a.txt: empty (same 27 as main)
Final full suite:                  6 properties, 2676 tests, 27 failures   evidence/final-full.log, final-failures
  comm -3 base-failures final-failures: empty                              evidence/failure-comparison.txt
Focused (CLI, wait, results, token, request API, transport, confirmation, controller, delay, help):
                                   185 tests, 0 failures                   evidence/focused.log
Python script tests:               OK (includes 8 new)
mix format --check-formatted (MIX_ENV=test), git diff --check: pass
mix precommit --max-cases 4: exit 1 at the known hygiene stop
  ** (Mix) Repository hygiene failed: %{operator_path: 1}               evidence/precommit.log
  (compile --warnings-as-errors ran before it with no warning; tickets/ is unchanged)
foreman check: tickets valid
```

## Review (own diff, Standards then Spec, plus a short Risk note): `evidence/review.md`

- Standards: three Minor findings, all fixed: `hold/0` returns at once when the delay is unset; the
  timing test margin is now 1 s; a Python name. Kept with reason: the comment on the new `diagnostics/1`
  clause (a wire-shape fact), the runtime.exs pointer comment, and the exit codes repeated in the
  script (an outside check must not import the code it checks). No open Critical or Important finding.
- Spec: every brief item is met. Declared partial: `try_it_missing` itself is not reproduced in scratch,
  because it needs a forge snapshot and try-it paths; the same slow-reply refusal path is shown with
  `not_committed`, and `try_it_missing` through a resend is tested in fm-y8g.2. The wait stderr fix is
  added scope, allowed by the brief. No open Critical or Important finding.
- Risk: the safety fact (the live board never holds a reply) is proven by running the real config
  (`guard-proof.txt`).

## Open

- Coordinator's half: the CLI install chore card, the live run under load, closing the five tickets
  and ticking fm-hwc item 2.
- An unexplained SIGTERM stopped the scratch board twice (once at 18:30:28, once around 17:58). I did
  not send either; the board ran under `nohup` from my shell then. Afterwards I ran it in the scratch
  tmux server and it stayed up. No other process was touched.
- `foreman_ask_proof_preview` (scratch database) and `/private/tmp/ask-proof/` are left in place for
  re-checks. No connections are open. Drop them with `dropdb foreman_ask_proof_preview` when done.
- Possible follow-up, not filed: the card JSON's `kind` field shares its name with the result `kind`.
  The fix makes the CLI ignore a `kind` that has no `message`, but `--json` readers of `wait` see
  `"kind": "decision"` next to result kinds of other commands. Worth a line in the skill's outcome
  table (sk-tw7).
- Lesson for the coordinator: I ran `mix format` in the dev environment while a dev-env scratch board
  ran on another OTP, and that broke the board. Run format with `MIX_ENV=test` while a dev preview is
  up. No ticket created.

## Processes started and stopped

| PID | What | Started | Stopped |
|---|---|---|---|
| 22776 | baseline `mix test` subshell | 17:24 | ended by itself |
| 64004 | scratch tmux server `-L ask-proof-scratch` | 17:31 | `tmux -L ask-proof-scratch kill-server`, 18:47, checked gone |
| 64151 | scratch board beam (OTP 27) | 17:31 | `kill 64151`, 17:38 |
| 966 | aborted script run (python) | 17:36 | `kill 966`, 17:38 |
| 20879 / 20881 | scratch board bash / beam | 17:39 | `kill 20881`, 17:53; both gone |
| 10415 / 10418 | scratch board, 45 s hold | 17:53 | SIGTERM not from me, before 17:59; checked gone |
| 45465 / 45467 | scratch board | 18:00 | SIGTERM not from me, 18:30:28; checked gone |
| 73512 | scratch board beam in the scratch tmux window | 18:31 | `kill 73512`, 18:47; port 4848 free |

Python script runs and `mix` runs other than those above ended by themselves. Nothing was run against
port 4747, `foreman_dev`, or the default, `foreman` or `board` tmux servers. The only board calls were
`foreman progress`/`report` for fm-y8g.6 through the skill's sender.
