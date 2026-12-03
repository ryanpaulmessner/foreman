# fm-w7e.1 report

Implemented in `feat/status-decide`, against `1c210e8d6eb33d00e1000f2750ae19977a26b2a2`. No commits, CLI installation, ticket changes, or board deployment. The monitor, lifecycle machine, existing prompt modules, and pages are unchanged.

## Changed

- `Foreman.SessionStatus.decide/1` returns `%{status, kind, signal, rule_id, matched_lines}`. It follows report, spinner title, live prompt rule, idle title, then activity order. It accepts caller-supplied times and uses the 120-second quiet threshold. See `lib/foreman/session_status.ex:40`.
- `priv/session_status_rules.json:1` defines five prompt rules. `Foreman.SessionStatusRules` embeds them at compile time, so matching and the escript need no runtime rules-file lookup.
- `foreman session explain --file ... --title ... --harness claude [--json]` runs offline. `--command` can simulate a shell. Text and JSON include the decision fields, title, and signal order. Invalid arguments, unreadable files, and invalid UTF-8 return exit 1. See `lib/foreman/session_explain_cli.ex:6` and the dispatch in `lib/foreman/cli.ex:97`.
- API and offline defaults are documented in `docs/session-status-decision.md:1`. The offline activity fallback is working because a saved file has no activity history.

The pure function returns a single-read candidate. The future monitor must retain a stale report until two conflicting screen reads and confirm idle twice. Report sequence rejection also belongs to ingestion. These boundaries are explicit in `lib/foreman/session_status.ex:3` and `docs/session-status-decision.md:27`.

## Acceptance evidence

| Ticket acceptance | Evidence |
|---|---|
| Every rule has a saved match and no-match screen | `test/fixtures/session_status/manifest.json:1`; manifest-driven checks at `test/foreman/session_status_rules_test.exs:10`, coverage check at line 28. All five rules covered, including MCP input. |
| Quoted dialogs in idle scrollback give idle | Real quotations in `test/fixtures/session_status/quoted_idle.txt:9`; decision assertion at `test/foreman/session_status_test.exs:45`. MCP quotation rejection at `test/foreman/session_status_rules_test.exs:72`. |
| Spinner title wins over old dialog text | `test/foreman/session_status_test.exs:34`; Braille and all four half-circle glyphs at line 146. |
| A shell excludes title and prompt-rule signals | Shell table at `test/foreman/session_status_test.exs:183`; prompt-rule exclusion at line 56. CLI shell override at `test/foreman/session_explain_cli_test.exs:54`. |
| Explain text and JSON agree with the function for three screens | `test/foreman/session_explain_cli_test.exs:79`. The built escript also passed all eight saved screens in both formats, from outside the repo with unavailable board/database addresses and no tmux on PATH. See `evidence/escript-check.log:1` and its executable check, `evidence/check-escript.py:1`. |
| Function makes no tmux or database calls and reads no clock | Decision body at `lib/foreman/session_status.ex:40` and pure matcher at `lib/foreman/session_status_rules.ex:26`. Standalone execution without Ecto, Jason, or the Foreman application passed: `evidence/purity.log:1`. File reads occur only at rule compilation or in the CLI boundary. |

Additional checks cover report freshness and precedence, unknown harnesses, exact title prefixes, the quiet-time boundary, ANSI colors, selecting No, and a missing live horizontal boundary.

## Real screens

All captures used Claude Code 2.1.335, a scratch configuration directory, and a 120-column by 40-row pane under `/private/tmp/status-decide`. No live user session was captured. The initial version probe returned 2.1.334; the dialog sessions started on 2.1.335 after Claude updated.

Commands for every screen:

```sh
tmux -L status-decide-scratch capture-pane -p -J -t <pane> > <screen>.txt
tmux -L status-decide-scratch display-message -p -t <pane> '#{pane_title}' > <screen>.title
```

Each file below is under `test/fixtures/session_status/`, with a matching `.title` file and version in `manifest.json`.

| Screen | How captured | Negative screen |
|---|---|---|
| `tool_permission.txt` | In `capture:manual`, ask Write to create `demo.txt` containing hello. Capture before approval. | `quoted_idle.txt` |
| `bash_permission.txt` | Ask Bash to run `printf status-capture > bash-demo.txt`. Capture before approval. | `quoted_idle.txt` |
| `question.txt` | Ask AskUserQuestion for Blue or Green. Capture before answering. | `quoted_idle.txt` |
| `plan_approval.txt` | Enter plan mode, plan adding world to the file, then call ExitPlanMode. Capture before rejecting. | `quoted_idle.txt` |
| `mcp_tool_permission.txt` | In `capture:mcp`, call the scratch server's choose_color tool. Capture before tool approval. | `mcp_quoted_idle.txt` |
| `mcp_input.txt` | Approve the tool. The server sends elicitation/create with a required color enum. Capture before cancelling. | `mcp_quoted_idle.txt` |
| `quoted_idle.txt` | Ask Claude to quote the permission, question, and plan labels without tools, then end its turn. Capture the idle editor below the quotations. | No rule matches. |
| `mcp_quoted_idle.txt` | Ask Claude to quote the MCP input text and controls without tools, then end its turn. | No rule matches. |

Full capture notes are at `test/fixtures/session_status/README.md:1`. The private tmux server is stopped. MCP input is covered; no prompt type was omitted.

## TDD

Each implementation slice has saved failing-assertion and passing logs in `evidence/`:

- `red-activity.log` / `green-activity.log`: quiet-time boundary.
- `red-title.log` / `green-title.log`: title signals and exclusions.
- `red-tool.log`, `red-bash.log`, `red-question.log`, `red-plan.log`, `red-mcp.log`, with corresponding green logs: each prompt rule.
- `red-rule-order.log` / `green-rule-order.log`: rule precedence.
- `red-report.log` / `green-report.log`: fresh reports.
- `red-cli.log` / `green-cli.log`: text and JSON command output.
- `red-selection.log` / `green-selection.log`: permission remains waiting when No is selected.
- `red-boundary.log` / `green-boundary.log`: a missing horizontal boundary must not scan the whole transcript.
- `red-utf8.log` / `green-utf8.log`: the review correction below.

## Review

Axes ran sequentially on the uncommitted diff against the supplied SHA. No subagents were used.

### Standards

One Important finding, fixed. An invalid UTF-8 screen made the matcher raise, and the existing CLI rescue returned a generic warning with exit 0. The file boundary now rejects invalid UTF-8 with an explicit error and exit 1. Regression: `test/foreman/session_explain_cli_test.exs:10`. The rebuilt escript confirms the fix at `evidence/escript-check.log:9`.

No Critical or Important findings remain after re-reading the corrected path and rerunning the checks. No state-machine violation: this is a stateless observation transform, not lifecycle mutation. Initial review notes are in `evidence/review-standards.md`.

### Spec

No Critical or Important findings. All ticket interfaces and acceptance lines are covered. No board integration was added. Initial review notes are in `evidence/review-spec.md`.

Declined to judge on both axes: monitor confirmation/caching, live-name explain, report ingestion, cards, and UI belong to later tickets. The fixtures certify the captured 2.1.335 layouts, not every terminal width or future Claude version.

## Final gate

Tests used `MIX_TEST_PARTITION=status-decide`, `TMPDIR=/private/tmp/status-decide/`, and PATH without Pi shims. The isolated test database was created and migrated before the baseline run. OTP is 29; this checkout has no `.tool-versions`.

The touched-suite command was:

```sh
mix test --max-cases 4 \
  test/foreman/session_status_test.exs \
  test/foreman/session_status_rules_test.exs \
  test/foreman/session_explain_cli_test.exs \
  test/foreman/cli_test.exs \
  test/foreman/session_lifecycle_test.exs
```

The full-suite command was `mix test --max-cases 4`. Other checks were
`MIX_ENV=test mix compile --warnings-as-errors`, `mix format --check-formatted`,
`git diff --check`, and `python3 -B -m unittest discover -s test/scripts`.

| Check | Result |
|---|---|
| Touched suites plus existing CLI and lifecycle suites | **118 tests, 0 failures**, `evidence/touched.log:1`. |
| Compile with warnings as errors | Exit 0, no output. |
| Format check and git diff check | Both exit 0, no output. |
| Python precommit tests | **24 tests, OK**, `evidence/python-tests.log:1`. |
| Built worktree escript | All eight screens pass in text and JSON; invalid UTF-8 returns exit 1. Not installed. |
| Baseline full suite | **5 properties, 1670 tests, 29 failures**, `evidence/base.log`. |
| Final full suite | **5 properties, 1751 tests, 28 failures**, `evidence/final-suite.log`. No new failure names. |
| `mix precommit --max-cases 4` | Stops at the existing hygiene failure, `%{operator_path: 1}`, in unchanged `tickets/fm-4sj.md`. `evidence/precommit.log:1`. |

`comm -13 base.failures final.failures` is empty. The raw difference is the baseline CLITransportTest failure, which passes in isolation before and after. PaneEnvironmentTest failed in both full suites, failed the first baseline retry, and passes the final isolated retry. Excluding those two named flaky suites leaves the same 27 failures on both sides. CoordinatorIntegrationTest did not fail. Full lists and the empty comparisons are in `evidence/base.failures`, `evidence/final.failures`, and `evidence/comparison.log:1`.

For the precommit comparison, the unchanged hygiene checker scanned the pinned base's tracked blobs through `git show`. It found the same single operator-path violation. Normalized precommit diagnostics compare equal with `comm`; see `evidence/base-hygiene.log:1` and `evidence/comparison.log:3`. Because hygiene stops the alias, compilation, formatting, Python tests, and the full Elixir suite were also run separately.

## Open items

No open fm-w7e.1 implementation or review findings. The pre-existing hygiene failure and baseline test failures remain unchanged. Their names are saved in the evidence lists; most failures concern Linux-specific Beads helpers, filesystem watching, or existing session/tmux integration. They were not repaired in this ticket.

No browser check was needed. No page, live board database, or user settings changed.
