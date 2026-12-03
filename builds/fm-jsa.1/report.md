# fm-jsa.1 — prompt-box readers

Latest verification and review follow-up: **Round 3**, below. Earlier gate totals and round-specific source references are retained as history.

## Changed

Added `Foreman.PromptBox` in `lib/foreman/prompt_box.ex`:

- `read("claude", screen)` and `read("pi", screen)` return `{:ok, text}`, `{:ok, ""}`, or `{:error, :cannot_read}`.
- `equal?(left, right)` compares whitespace-separated words, preserving case and other characters.
- Readers join visible editor rows and refuse missing borders, dialogs, the Pi model picker and Claude collapsed pastes.
- Claude now requires `capture-pane -p -e` for visible input; wholly dim suggestions mean empty. Nonempty plain Claude captures and mixed typed/dim input are refused. Pi remains on plain `capture-pane -p`.

No existing production file changed. No board, typing, database or FSM behavior changed. All work remains uncommitted and the new files are untracked. No tickets were created or closed.

## Acceptance evidence

| Ticket acceptance | Evidence |
| --- | --- |
| Each saved screen returns text, empty or cannot read | `test/foreman/prompt_box_test.exs:8`, `:21`, `:33`, `:127`, `:141` and `test/foreman/prompt_box_ansi_test.exs:8-47` cover every captured screen and its saved capture variants |
| Real 1900-byte drafts read back equal | `test/foreman/prompt_box_test.exs:8` and `:21`; exact input in `test/fixtures/prompt_boxes/long-draft.txt:1`; both long drafts were left without Enter |
| Existing empty checks retain their answers | `test/foreman/prompt_box_test.exs:147` and `test/foreman/prompt_box_ansi_test.exs:49` exercise the unchanged checks, including working Pi and styled/unstyled Claude suggestions |

Comparison checks: `test/foreman/prompt_box_test.exs:229`. Missing/clipped screens: `:183`. Blank continuation rows: `:201`.

### Real captures (round 1; later additions below)

Provenance, launch commands, versions and each capture procedure are in `test/fixtures/prompt_boxes/README.md:1`; the per-screen table starts at `:22`.

Captured Claude Code 2.1.335 and Pi 1.0.0 at 120×70, exclusively on `tmux -L box-reader-scratch` in `/private/tmp/box-reader/`. Pi used `--no-session --model openai-codex/gpt-6-astra` throughout. No live pane was read.

- Claude: empty after a short OK turn; literal short draft; paced literal long draft; workspace permission dialog; real AskUserQuestion options.
- Pi: empty editor; literal short and long drafts; real built-in confirm and select dialogs invoked by a scratch extension. The extension performed no action and used no model tokens.
- Extra captures: a one-call Claude paste collapsed into opaque markers, and Pi's built-in `/model` picker.

Every screen was captured with and without `-J`. Both work; neither client relies on terminal soft wrapping for these editor rows, so the reader joins rows itself. The scratch extension source and precise capture steps are in the fixture README. Scratch processes were stopped by PID; only the scratch tmux server was removed.

## TDD evidence

`evidence/red-compare.log`, `red-claude.log`, `red-pi.log`, `red-dialog.log`, `red-collapsed.log`, `red-picker.log`, and `red-blank-row.log` record assertion failures before each implementation/fix. The reader stubs returned cannot_read; the compare stub returned false. Missing dialog, picker and paste guards each produced the wrong text result before their fixes. Final focused results are in `evidence/final-targeted.log`.

## Review (round 1)

Fixed base: `1c210e8d6eb33d00e1000f2750ae19977a26b2a2`, also HEAD. No commits were made. Since all changes are new files, `evidence/review-diff.patch` includes their `/dev/null` diffs; the tracked three-dot diff is empty. Axes were run sequentially without subagents.

### Standards

No findings. Pure parsing needs no FSM. Tests use the public readers and a fake external tmux boundary; no new test processes or sleeps. Re-reviewed the final blank-row fix. Detail: `evidence/review-standards.md`.

### Spec

One Important finding fixed: trimming rendered rows removed blank continuation indentation, causing a valid multiline Claude draft to be refused. The guard now accepts blank continuation rows; the regression failed before the fix and passes afterward (`test/foreman/prompt_box_test.exs:98`). Dialog, picker and collapsed-paste refusals were also fixed during the test-first slices. No open Critical or Important findings. Detail: `evidence/review-spec.md`.

Deferred to the next ticket: sender pacing and lifecycle checks. No send path was changed here.

## Final gate (round 1)

All Mix runs used `MIX_TEST_PARTITION=box-reader`, `TMPDIR=/private/tmp/box-reader/`, and PATH without `.pi/agent/shims`. Test database creation and migration ran before the baseline. OTP is 29; this checkout has no `.tool-versions`.

- Focused command: `mix test test/foreman/prompt_box_test.exs test/foreman/chat_prompt_test.exs test/foreman/question_prompt_test.exs test/foreman/coordinator_note_test.exs test/foreman/queued_notes_test.exs --max-cases 4` — **37 tests, 0 failures**.
- Baseline `mix test --max-cases 4` — 5 properties, 1670 tests, 27 failures.
- Final `mix test --max-cases 4` — **5 properties, 1678 tests, 27 failures**.
- Sorted failing-test names compared with `comm -3`: **no differences** (`evidence/failures.comm`, empty). Complete lists and outputs are in `evidence/base-failures.txt`, `final-failures.txt`, `base-test.log`, `final-test.log`.
- CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest rerun separately: **2, 1 and 9 tests, all passing**.
- `mix precommit`: exit 1 at the existing hygiene check, exactly as baseline: `Repository hygiene failed: %{operator_path: 1}`. `comm -3` of baseline/final output is empty (`evidence/precommit.comm`). Compile with warnings-as-errors passed before that check.
- `mix format --check-formatted`: passed.
- Precommit's Python step run separately: **24 tests, OK** (`evidence/python-tests.log`). Its Elixir step was covered by the full run above.

## Open / not verified (round 1)

The best-effort `foreman report` call warned that foreman and spool were unavailable; the board event was not saved. This report file is available at the requested path.

The baseline failures and hygiene finding remain unchanged; this is not an all-green repository gate. No browser check was needed because no page changed.

**Important for fm-jsa.2:** a fast Claude long paste can render only `[Pasted text #N]`. It cannot be read back from the screen and must get no Enter. The paced 1900-byte capture passes, but does not prove the current one-call typing path can read every long paste. See `test/fixtures/prompt_boxes/README.md:92`. No retry or pacing policy was added.

The reader does not prove readiness or eliminate the spec's check-to-key race. Unsupported or clipped terminal layouts still require refusal, not a forced send.

## Round 2

### Changes and evidence

Both Important coordinator findings were reproduced before changing the relevant code.

1. **Labelled Pi top border.** The real working-empty capture returned transcript text plus `── ⠙ Working ─…` as input with the old parser. Pi now accepts the labelled rule as a top border only (`lib/foreman/prompt_box.ex:64`). The newest candidate bottom must still be a plain rule; a labelled candidate ends the read with cannot_read rather than falling back to an older transcript rule (`:48`).
   - New real captures: `pi-working-empty.txt`, `pi-working-draft.txt`, and their `-joined.txt` variants in `test/fixtures/prompt_boxes/`.
   - Real-screen regression: `test/foreman/prompt_box_test.exs:33`.
   - Labelled-bottom refusal: `:42`.
   - Red logs: `evidence/r2-red-working.log` and `r2-red-bottom.log`.
2. **Five/six-line footers.** Removed the four-line footer cap. The reader takes the newest border candidate within the last twelve rows after trailing blank padding, validates that it is a plain bottom, then validates the top and input. Claude still requires the prompt glyph on its first input row. It does not try older candidates when the newest is malformed.
   - Built empty/draft screens with five and six footer lines for both clients, plus a working Pi draft: `test/foreman/prompt_box_test.exs:49`.
   - Search-window boundary: `:104` (eleven footer rows accepted; twelve puts the border outside the search window and is refused).
   - Red log: `evidence/r2-red-footer.log`.

Additional checks:

- Markdown `---` and rendered horizontal rules in the transcript above the box do not become borders or input: `test/foreman/prompt_box_test.exs:63`.
- A malformed latest box does not fall back to transcript borders: `:96`.
- Dialogs and pickers remain refused with five/six footer rows: `:113`.
- Existing readiness checks remain unchanged, including refusal of both new working Pi screens: `:146`.

### Capture provenance

The new real screens were captured on 2026-12-03 at 120×70 in `/private/tmp/box-reader/pi-r2`, on `tmux -L box-reader-scratch`. Pi 1.0.0 was launched with `--no-session --model openai-codex/gpt-6-astra --no-extensions`. The short request was `Run only the bash command sleep 20, then reply OK.` While the working label showed, the empty screen was captured, then `Check the reader while work continues.` was typed with `send-keys -l` and captured without Enter. Both capture modes were saved unchanged.

An earlier scratch attempt with ordinary extensions did not show a labelled border; it is not a fixture. Disabling extension discovery for the capture also kept the requested model from being rerouted. No global settings changed, no live panes were captured, and scratch processes were stopped by PID. Details: `test/fixtures/prompt_boxes/README.md:67`. Footer and Markdown cases are explicitly built tests, not claimed as real captures.

### Review

Ran Standards, then Spec, without subagents. Standards: no new findings. Spec: both Important coordinator findings fixed; no open Critical or Important findings. Notes: `evidence/r2-standards.md`, `r2-spec.md`. The current additive diff is saved as `evidence/r2-review-diff.patch`; round-1 evidence is retained separately.

### Final gate

Same partition, temporary directory and filtered PATH as round 1.

- Focused command listed above: **44 tests, 0 failures** (`evidence/r2-final-focused.log`).
- Final `mix test --max-cases 4`: **5 properties, 1685 tests, 27 failures**, exactly the base's failing-test names. `comm -3 evidence/base-failures.txt evidence/r2-final-failures.txt` is empty (`evidence/r2-final-failures.comm`).
- The first round-2 full run had 28 failures: the extra was the known-flaky `Foreman.PaneEnvironmentTest`. It passed alone (1 test, 0 failures), then the full suite was rerun and returned to the same 27 baseline failures. All three logs are retained: `r2-full.log`, `r2-pane-environment.log`, `r2-final-full.log`.
- `mix precommit`: same baseline exit 1 at hygiene, `Repository hygiene failed: %{operator_path: 1}`. Its output comparison is empty (`evidence/r2-final-precommit.comm`). Compile with warnings-as-errors passed before hygiene.
- `mix format --check-formatted`: passed.

No UI, sender, readiness, database or FSM changes. No commit or ticket change. The pre-existing suite and hygiene failures remain open; the Claude collapsed-paste limit remains as documented. The round-2 `foreman report` call succeeded with `stage: reported`.

### Correction check for the coordinator

I treated idle captures as sufficient evidence for both border shapes and copied the old footer cap; the reader needed separate top/bottom rules and working/status-layout coverage. No matching earlier lesson was found in the checked ticket, hook or feedback guidance.

- check: better parser API, `lib/foreman/prompt_box.ex`, backed by `test/foreman/prompt_box_test.exs:33-123`.
- blocks: using a plain-only Pi top rule; accepting a labelled bottom or older transcript fallback; refusing a five-line footer.
- passes: empty and draft input under plain or working top borders, including five/six-line footers; dialogs still refuse.
- build state: built and verified red/green. A lesson ticket is left for the coordinator because this build is forbidden to create tickets.

## Round 3

### Decision and changes

**Claude uses `capture-pane -p -e`, optionally `-J`. Pi continues to use plain `capture-pane -p`, optionally `-J`.** The module doc records these requirements at `lib/foreman/prompt_box.ex:7-14`.

A plain capture has discarded the information needed to tell a draft from a suggestion. The Claude reader therefore accepts plain captures only when the visible input is empty. Every nonempty plain Claude box returns `{:error, :cannot_read}`, including the actual suggestion and old short/long draft fixtures (`test/foreman/prompt_box_ansi_test.exs:31`).

The internal `Foreman.PromptBox.Ansi` decoder preserves SGR dim state across rows, handles resets and colour parameters, and refuses unsupported escapes/styles. It does not confuse a true-colour or indexed-colour value of 2 with the dim attribute (`lib/foreman/prompt_box/ansi.ex:46-64`). The reader uses the visible text to locate borders, then the attributed characters to classify the input:

- Wholly dim non-whitespace input: `{:ok, ""}`.
- Wholly non-dim typed input: `{:ok, text}`.
- Mixed typed/dim non-whitespace input, in either order: `{:error, :cannot_read}`. Enter's behavior on a mixed completion was not established, so the reader must not return a prefix that could compare equal while Enter accepts more.

No existing readiness predicate, tmux transport, board state, or keystroke path was changed.

### Real capture evidence

All new files are real captures from Claude Code 2.1.335 at 120×70, in `/private/tmp/box-reader/claude-r3`, using only `tmux -L box-reader-scratch`. Claude used the same `--setting-sources "" --strict-mcp-config` flags. No live session was read. Scratch processes were stopped by PID.

The first two completed short turns showed no suggestion. After the third (`Give a short plan for a CLI todo app in Python. Do not write files or use tools.`), Claude showed **`go ahead and build it`** as a real suggestion. Its row contains `ESC[39m`, the prompt glyph and U+00A0, then `ESC[2mgo ahead and build itESC[0m`. A fabricated suggestion screen was not needed.

Saved in `test/fixtures/prompt_boxes/`:

| Capture | Result / evidence |
| --- | --- |
| `claude-suggestion-ansi.txt`, `claude-suggestion-ansi-joined.txt` | Real wholly dim suggestion; reads empty |
| `claude-suggestion-plain.txt` | Same suggestion without styles; cannot read |
| `claude-short-ansi.txt`, `claude-short-ansi-joined.txt` | Real short draft, non-dim; exact text recovered |
| `claude-long-ansi.txt`, `claude-long-ansi-joined.txt` | Real 1900-byte draft, non-dim, paced literal typing; compares equal; never submitted |
| `claude-permission-ansi.txt` | Real workspace trust dialog; cannot read |
| `claude-placeholder-ansi.txt`, `claude-empty-ansi.txt` | Real startup placeholder and genuinely blank styled prompt; both read empty |
| `claude-suggestion-prefix-ansi.txt` | Typed `go ahead` into the suggested box without Tab or Enter; the suggestion disappeared and the typed prefix was non-dim |

Typed short/long input begins with `ESC[39m❯` and U+00A0, followed by non-dim text. **No real mixed typed-plus-dim completion was observed.** A built byte-pattern test covers that case conservatively by refusing it, not by assuming Enter ignores the completion. Capture procedure and all three prompts are recorded in `test/fixtures/prompt_boxes/README.md:97`.

### Tests and review

- Real suggestion/placeholder/empty: `test/foreman/prompt_box_ansi_test.exs:8`.
- Real short/long typed drafts and typed replacement prefix: `:19`.
- Plain-capture refusal: `:31`.
- Styled dialog refusal: `:45`.
- Legacy checks: `:49`.
- Built mixed completion, wrapped dim text, resets, colour parameters, opaque pastes and unsupported sequences: `:81` onward.
- Round-2 border/footer/Markdown tests still pass; Claude draft tests now use their real styled counterparts, as required by the new capture contract.

Test-first evidence: `evidence/r3-red-ansi.log` shows the old reader returning suggestion text from the plain capture and refusing the readable styled states. `r3-red-mixed.log` shows the first implementation incorrectly returning a typed prefix for mixed content before that behavior was changed to refusal.

Standards, then Spec review were run without subagents. Standards: no findings; the internal decoder is a pure parser, not a workflow requiring an FSM. Spec: the coordinator's Important ghost-text finding is fixed. An additional Important self-review finding—assuming a trailing dim completion could safely be excluded before Enter—was fixed by refusing all mixed content. No open Critical or Important findings. Notes: `evidence/r3-standards.md`, `r3-spec.md`; additive diff: `r3-review-diff.patch`.

### Hazard and required follow-up for fm-jsa.2

**Enter on an empty typed buffer that shows a Claude suggestion can accept and submit the suggestion** (coordinator-observed behavior; not exercised here). The new `{:ok, ""}` result means there is no typed draft; it does **not** mean Enter is harmless. The typing ticket must type its intended text first, capture Claude with `-e` again, verify the complete non-dim draft equals the sent text, and only then consider Enter. No Enter was pressed on the saved suggestion or any of the saved drafts.

The existing checks **do not see the suggestion as empty**:

- `Foreman.ChatPrompt.idle?(plain_suggestion)` is `false`.
- `Foreman.SessionTmux.prompt_ready(...)` is `{:error, :prompt_busy}`.
- They also refuse styled suggestions (and the other styled captures), because they do not decode SGR.

Those results are exercised at `test/foreman/prompt_box_ansi_test.exs:49`; both implementations remain unchanged. Simply changing the capture flags while still calling the old Claude idle predicate will not solve the hold. fm-jsa.2 must integrate the new reader and the separate lifecycle check deliberately.

Mixed-completion Enter behavior remains unverified because no mixed state was observed; it cannot authorize a send since the reader refuses that state. The spec's check-to-key race and the collapsed-paste limit also remain.

### Final gate

All commands used the same test partition, temporary directory and filtered PATH as earlier rounds.

- Focused command: `mix test test/foreman/prompt_box_test.exs test/foreman/prompt_box_ansi_test.exs test/foreman/chat_prompt_test.exs test/foreman/question_prompt_test.exs test/foreman/coordinator_note_test.exs test/foreman/queued_notes_test.exs --max-cases 4` — **54 tests, 0 failures** (`evidence/r3-final-focused.log`).
- Final `mix test --max-cases 4` — **5 properties, 1695 tests, 27 failures** (`evidence/r3-final-full.log`). Sorted failing-test names match the base exactly; `evidence/r3-final-failures.comm` is empty. One intermediate full run had an extra failure in the known-flaky `PaneEnvironmentTest`; its immediate isolated retry also failed. The subsequent final full run passed that test and returned to exactly the 27 baseline failures. The failed runs are retained as `evidence/r3-full-flake.log` and `r3-pane-environment.log`; no failure was filtered out of the final comparison.
- `mix precommit` — same existing hygiene failure and exit 1. Its output matches the base exactly; `evidence/r3-final-precommit.comm` is empty. Compile with warnings-as-errors passed first.
- `mix format --check-formatted` — passed after correcting formatting.

No commits or ticket changes. Baseline suite/hygiene failures remain open. The correction is enforced by the styled/plain and mixed-content regressions; any lesson ticket remains for the coordinator under the build's no-ticket-creation rule.

