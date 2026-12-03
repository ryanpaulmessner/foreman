# fm-y8g.5: CLI help

Implemented in `feat/cli-help`, uncommitted, against `72eb7e36b0a991c7af7f04a7a61e856c446b2da7`.

## Changed

- `lib/foreman/cli_help.ex`: one reference table with 55 command paths, parser-wide flag sets, descriptions, usage and card/wait exit codes. Literal switches are distinguished from negatable OptionParser booleans.
- `lib/foreman/cli.ex:93`: help returns before command execution. Existing parsers and transport are unchanged. `--help` after `--` remains positional data.
- `lib/foreman/cli_example_check.ex`: offline Markdown command/flag checks, including inline, fenced and indented examples, continuations, quoted values, environment assignments, comments and source lines. It checks names, not required arguments, ticket existence or board policy.
- `lib/mix/tasks/foreman.cli.docs.ex`: `MIX_ENV=test mix foreman.cli.docs` regenerates the reference at `docs/sessions/bb-cli.md:411`.
- Docs distinguish planned commands and deliberately invalid examples from current invocations. Historical output is marked as output. No checker allowlist was added.

No parser flag was removed or tightened. No machine, wire envelope, database, skill file or installed CLI was changed. No commits, ticket changes, live-board tests or installs were made. Browser checks do not apply.

## Acceptance evidence

| Acceptance | Evidence |
|---|---|
| `help ask` lists every accepted flag | `test/foreman/cli_help_test.exs:36` independently extracts parser declarations and compares names/types in both directions; `:209` checks visible ask help. |
| Adding a parser flag fails; stale reference fails | Actual parser-only mutation failed with `undocumented mutation-probe`; table-only mutation failed with `stale mutation-probe` and the generated-reference assertion. See `evidence/mutation-parser.log`, `mutation-table.log`; guard at test `:36`, reference at `:131`. Mutations were removed. |
| Unknown flag reports file and line | Test `:137`, fixture `test/fixtures/cli-help/unknown.md:5`; built escript exits 2 and prints `test/fixtures/cli-help/unknown.md:5: unknown flag for ask review_ui: --no-such-flag`. |
| Own docs pass in the suite | Test `:204` checks all 149 `docs/**/*.md` files plus README and AGENTS. Built escript independently returned 0 with no findings. |
| Previously accepted examples still parse | Test `:120` parses all 18 historical `board` examples from bb-cli through the existing parser (dispatch supplies its already-required build name). Test `:177` preserves positional `--help` after `--`. |
| All help forms, no board activity | Test `:5` checks both command-specific forms for all 55 paths, HTTP/spool boundary observers, nonexistent cwd, and root help. Test `:145` covers nested paths. Actual escript: 110 equivalent command-specific invocations plus root help, all exit 0, empty stderr, no token, URL set to unused port 1. See `evidence/escript-all-help.log`. |
| Markdown known/unknown cases | Tests `:137`, `:154`, `:160`, `:194`; fixtures cover unknown commands, multiple bad flags, exact continuation lines, quoted values, comments, shell pipelines, environment assignments, negative numeric values, negated booleans versus literal switches, missing files and empty input. |
| Machine docs match code | Regenerated DeliveryMachine and RequestWait with `mix foreman.fsm.docs Foreman.DeliveryMachine Foreman.RequestWait`; no diff in `docs/machines/`. See `evidence/fsm-final.log`. |

Failing-first logs are in `evidence/red-*.log`; each corresponding final test is green. The table consistency seam was proved by real parser/table mutations rather than an empty initial implementation. The parser-only mutation run also exposed a help-placeholder checker issue, fixed before the final gate.

## Command-to-parser inventory

Every table entry is listed below. Container paths have help even when execution requires a subcommand. Shared parser flags remain accepted even where a command ignores them.

| Commands | Parser module |
|---|---|
| `help` | `Foreman.CLIHelp` (dispatch in `Foreman.CLI`) |
| `ask`, `ask decision`, `ask chore`, `ask batch`, `ask review_ui`, `ask push`, `ask open_pr`, `ask merge`, `ask session_waiting`, `ask update` | `Foreman.CLI` |
| `wait`, `withdraw`, `card-reply` | `Foreman.CLI` |
| `dispatch`, `progress`, `report`, `review`, `changes`, `commit`, `abandon`, `revive` | `Foreman.CLI` |
| `epic`, `epic create`, `epic spec`, `epic approve`, `epic ticket`, `epic abandon`, `epic revive` | `Foreman.CLI` |
| `attach`, `detach` | `Foreman.CLI` |
| `session`, `session register`, `session capture`, `session-hook` | `Foreman.CLI` |
| `answer` | `Foreman.AnswerCLI` |
| `coordinator` | `Foreman.CoordinatorCLI` |
| `adopt` | `Foreman.AdoptCLI` |
| `doc`, `doc path`, `doc path note` | `Foreman.DocCLI` |
| `new`, `ready`, `update`, `close`, `reopen`, `dep`, `dep add`, `dep rm`, `tree`, `renumber`, `check` | `Foreman.TicketCLI` |
| `show`, `ls`, `note` | `Foreman.TicketCLI` or `Foreman.CLI`, selected by existing routing |

The brief names `session_explain_cli.ex`, but it does not exist on this base. `session explain` and `session report` are planned in another spec, not executable commands here. The argv search also found process-launch helpers (`SessionLaunch`, `OSNotifications`, `Beads.Command`); these do not parse the foreman CLI.

## Markdown findings

Final actual-escript checks:

- All repo docs, README and AGENTS: **exit 0, no findings** (`evidence/docs-final-findings.txt`).
- Read-only copy of `~/.agents/skills/foreman/SKILL.md`: **exit 0, no findings**.
- Read-only copy of `~/.agents/skills/dispatch/SKILL.md`: **exit 0, no findings** (`evidence/skills-final-findings.txt`). Copies were compared byte-for-byte with their sources. Neither source was edited.
- Invalid fixture: **exit 2**, unknown command at line 2 and unknown flag at line 5 (`evidence/unknown-final-findings.txt`).

The initial refined repo scan found 22 problems; full file:line output is in `evidence/docs-findings-refined.txt`:

| Original locations | Finding and disposition |
|---|---|
| `docs/design.md:447` | `link` is not implemented. Replaced runnable-looking advice with that fact. |
| `docs/sessions/bb-rename.md:48`, `docs/sessions/fm-adopt.md:109` | Version/check output looked like invocations. Marked as output comments. |
| `docs/specs/cli-truth.md:20,129` | `requests` is a non-goal; `--no-such-flag` is an intentional negative example. Kept those meanings, made their non-invocation status explicit. |
| `docs/specs/doc-layout.md:75` | `doc index` is planned, not implemented. Labelled the planned subcommand. |
| `docs/specs/safe-send.md:26,47,79,92` (two spans), `96,137,144,151,169` | `send` is planned. References now say so without presenting current executable examples. |
| `docs/specs/search.md:7,22` | `search` is proposed. Labelled proposed subcommand syntax. |
| `docs/specs/session-status.design.md:214`; `docs/specs/session-status.md:51,76,106` | `session report` / `session explain` are planned. Labelled planned subcommands. |

The checker deliberately does not treat prose, shell comments, or labelled proposal spans such as `planned: foreman send` as invocations. It does not run examples. It is not a full shell interpreter.

## Review: Standards

Reviewed first against root AGENTS, formatter configuration and the house baseline. No nested standards files were found. Parsing/rendering are pure transforms, so no new FSM is required. No new dependencies, dynamic atoms or test-owned processes were added.

Minor fixed: simplified line counting and removed an unnecessary guard. No open Critical or Important findings. Declined: unchanged platform-dependent tests and the pre-existing ticket hygiene violation.

## Review: Spec

Reviewed second against fm-y8g.5 and decision 8. Important findings fixed with regression evidence: missing nested help paths; checker missed quoted/placeholder environment assignments; shell comments were mistaken for flags/commands; literal switches incorrectly accepted negated forms. The table now drives both docs and help and distinguishes switch types.

No open Critical or Important findings. Declined: implementing planned commands or changing skill content; these are outside this ticket. Approved spec intent was preserved while distinguishing proposals from runnable examples.

## Review: Risk

Reviewed third. Important fixed: initial help interception consumed positional `--help` after `--`. Test `:177` failed before the fix and now verifies the original payload reaches the transport boundary unchanged.

Safety fact, proof level 4: non-help calls retain existing parsers/transport, while help returns before side effects. The 18 legacy parser examples, all-path boundary-observer tests, and 111 actual escript probes prove the relevant paths. No wire or persistence change. No open Critical or Important findings. Declined: installation/live-board verification, explicitly forbidden by the brief.

Full review notes: `evidence/review.md`. No subagents were used.

## Final gate and baseline comparison

Environment: OTP 29; this checkout has no `.tool-versions`. Every Mix test used `MIX_TEST_PARTITION=cli-help`, `TMPDIR=/private/tmp/cli-help/`, shim-free PATH, and `--max-cases 4`. The isolated test database was created and migrated before the baseline run; no development database was touched.

```text
Focused suites: cli_help, cli, ticket_cli, doc_cli, coordinator_cli
51 tests, 0 failures

Baseline before source edits:
5 properties, 1822 tests, 28 failures

Final full suite:
5 properties, 1835 tests, 28 failures

comm -3 evidence/base.sorted evidence/final.sorted
<empty: exactly the same failing test names>

Required isolated reruns:
CoordinatorIntegrationTest: 2 tests, 0 failures
CLITransportTest: 12 tests, 0 failures
PaneEnvironmentTest: 1 test, 1 failure (same baseline failure)

mix compile --warnings-as-errors: pass
mix format --check-formatted: pass
python3 -B -m unittest discover -s test/scripts: 24 tests, OK
git diff --check: pass

mix precommit --max-cases 4: exit 1
** (Mix) Repository hygiene failed: %{operator_path: 1}
```

The precommit blocker is in unchanged `tickets/fm-4sj.md`. Reading that file directly from the pinned base and running `Foreman.Hygiene.violations/1` returns `[:operator_path]`; the file has no diff against the base. The later precommit steps were therefore run separately. This is **not** a claim that precommit is green.

The 28 unchanged failures comprise JournalLockTest (4), Beads.CommandTest (5), Beads.SyncJobTest (6), SessionsTest (10), SessionTmuxTest (1), TicketFiles.ReaderTest (1), and PaneEnvironmentTest (1). Logs show Linux `prctl`/journal/inotify assumptions, unavailable Claude on the shim-free PATH, and tmux behaviour. Full names and outputs are retained in `evidence/base.sorted`, `final.sorted`, `baseline.log`, `gate-suite.log` and the isolated-rerun logs. `evidence/failure-diff.txt` is empty.

## Open / not verified

- The pre-existing hygiene violation and 28 baseline failures remain. No new failure was introduced; no unrelated fixes were made.
- Installation, live-board operation and future-command implementations were not attempted.
- Skills checks found no unknown command/flag names. Their outcome/exit-code prose still needs the separate skills ticket; this checker does not validate prose semantics.

## Round 2: preserve approved specs; cover merged session explain

This section supersedes round 1's claims about changing approved specs and checking every repo document. Those edits were wrong: approved specs describe intended behaviour, not only the current executable. The coordinator reverted them. Specs and `docs/design.md` were not edited in round 2; `evidence/r2/protected-docs.diff` is empty against the merged starting point.

### Coordinator-owned commits

- WIP: `f4b3c643d2c040417c79e3ab1d8141efa7db3a90` — `WIP: foreman help from one command table (fm-y8g.5)`.
- Merge: `5d407d9fd95d1ad7efe2ad3803a588f052d9951c` — `Merge remote-tracking branch 'origin/main' into feat/cli-help`.

Both commits and the CLI merge-conflict resolution belong to the coordinator. I read the log before editing. Round 2 changes are uncommitted; I made no commits.

### Finding A: suite scope, not spec wording

`test/foreman/cli_help_test.exs:205` now checks this explicit list:

- `README.md`
- `AGENTS.md`
- `docs/sessions/bb-cli.md`
- `docs/session-status-decision.md`
- `docs/sessions/bb-rename.md`
- `docs/sessions/fm-adopt.md`

The last two pass with the coordinator-approved output annotations already present. No further edits were made to them. Specs, design packs, notes, tickets and builds are outside the suite's document list. The generated reference now explains this scope instead of asking authors to relabel approved proposals.

`help --check` itself has no path exclusions. A real escript check of explicitly named `docs/specs/cli-truth.md` exits 2 and still reports the non-goal `requests` at line 20 and deliberately invalid `--no-such-flag` at line 129 (`evidence/r2/explicit-spec-check.txt`). The six named current references pass with exit 0 and no output.

### Finding B: merged command and parser guard

Added `session explain` to `lib/foreman/cli_help.ex:165`, with its own flag set at `:97`: `--file`, `--title`, `--harness`, `--command`, `--json`, plus the universal help switch. Usage accurately describes the offline saved-screen command, including required inputs and the absence of live-session-name support. The table now has 56 command paths; the parser inventory gains `session explain` → `Foreman.SessionExplainCLI`.

The independent flag guard now reads `session_explain_cli.ex` (`test/foreman/cli_help_test.exs:36`), and parser-discovery coverage includes it (`:86`). All table entries still exercise both help forms and the no-transport boundary (`:5`). A dedicated test at `:218` checks the explain text/flags and rejects board-only flags in its help. Regenerated `docs/sessions/bb-cli.md`; the existing stale-reference test passes.

Read `PromptBox` and `SessionStatus`, and searched their related modules for argv/OptionParser/CLI entry points. They add pure screen/status functions, not another CLI surface. `SessionExplainCLI` is the added argv parser; the merged CLI dispatch already routes it after the help clauses and was left unchanged.

One checker gap mattered to this scope: `docs/session-status-decision.md` invokes `./foreman`, which the checker previously skipped. A failing fixture now proves local-executable examples are checked (`test/foreman/cli_help_test.exs:227`); the scanner accepts `foreman` and `./foreman` at the command position. It does not execute either.

### Review and correction lesson

Standards, then Spec, then Risk were reviewed against `5d407d9` and the coordinator's two findings, without subagents. Both Important findings are resolved. No open Critical or Important implementation findings remain. The only additional change is recognizing the local executable spelling used by the newly named reference; its failing-first regression and the full existing checker fixtures pass. No parser, command dispatch, transport, machine or persistence code changed in round 2.

Lesson: I rewrote approved specs to make an overbroad documentation gate pass; the correct fix was to scope that gate to current references. Searching lesson tickets, hooks and feedback found no existing check for this exact mistake. The named-list change is built. A further check proposal for the coordinator to file (no ticket created, per the brief):

```text
check: review refusal, fm-y8g.5 coordinator gate
blocks: a changed path under docs/specs/ or docs/design.md in the CLI-help correction diff
passes: changes to lib/foreman/cli_help.ex, test/foreman/cli_help_test.exs and the generated bb-cli.md reference
build state: proposed; current protected-path diff check passed
```

No hook or skill files were edited. Broader hook implementation is outside this build's allowed files.

### Round 2 verification

All tests used the required partition, temp directory, shim-free PATH and `--max-cases 4`. No fresh merged-tree baseline was taken, as instructed.

```text
Merged tree before fixes: 13 help tests, 2 failures (the reported guards)
New regression run: session-explain help and ./foreman checker failures reproduced

Focused: help, CLI, ticket/doc/coordinator CLI, session explain,
         prompt-box/ANSI, session-status/rules
159 tests, 0 failures

Full suite: 5 properties, 1962 tests, 27 failures
comm -13 earlier-base.sorted round2-full.sorted: empty (no new failing names)
comm -23 earlier-base.sorted round2-full.sorted:
  PaneEnvironmentTest: service client environment does not reach new sessions,
  new windows or respawned panes

Isolated reruns:
CoordinatorIntegrationTest: 2 tests, 0 failures
PaneEnvironmentTest: 1 test, 0 failures
CLITransportTest: 12 tests, 0 failures

mix precommit --max-cases 4: exit 1, unchanged hygiene failure
** (Mix) Repository hygiene failed: %{operator_path: 1}

Separately: compile --warnings-as-errors PASS; format --check-formatted PASS;
Python script tests: 24 tests, OK; git diff --check PASS.

Built escript, no token, URL set to unused port 1:
help session explain / session explain --help: exit 0, identical text
help --check <six named current references>: exit 0, no findings
help --check docs/specs/cli-truth.md: exit 2, expected findings retained
Protected specs/design diff against 5d407d9: empty
```

Evidence is in `evidence/r2/`: red logs, focused/full logs, sorted failing names, `new-failures.txt` (empty), `base-only.txt`, isolated reruns, precommit output, escript outputs and protected-path check. The 27 remaining failures are all in the earlier baseline; there is no new name to explain. The earlier PaneEnvironmentTest failure passed both the full run and its isolated rerun. Precommit remains blocked by unchanged `tickets/fm-4sj.md`; this is not a green-precommit claim. No installation or live-board test was performed.

Minor follow-up: could not reproduce duplicate `--help` in raw worktree-escript stdout (the existing `command_flags/1` already deduplicates by name); added assertions against repeated flag lines/names and requiring exactly one `--help` for every command, then verified 15 help tests pass and all 56 actual-escript command helps have unique flags—no speculative renderer change was made (evidence: `evidence/minor/`).
