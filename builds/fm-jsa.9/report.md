# fm-jsa.9 report: the prompt reader reads Claude 2.1.336's cursor and OSC 8 link

Worktree `/Users/ryanmessner/dev/foreman-worktrees/prompt-reader`, branch `fix/prompt-reader`, uncommitted on top of `fe9f730`. No commits, pushes, ticket changes, board restarts or `foreman_dev` access. Evidence paths are relative to `/Users/ryanmessner/dev/foreman/builds/fm-jsa.9/`.

## What changed

- `lib/foreman/prompt_box/ansi.ex`
  - The decoder now removes OSC 8 link sequences that end with `ESC \` and keeps the link text (`ansi.ex:7`, `:11`). Every other escape still makes the screen unreadable, including OSC 8 ended by BEL, other OSC codes, unclosed links and DCS.
  - It now tracks reverse video (SGR 7 and 27) as well as dim (`ansi.ex:57-58`). Each character is `{grapheme, dim?, reverse?}`. Before, 7 and 27 were accepted and ignored.
- `lib/foreman/prompt_box.ex`
  - New rule (`prompt_box.ex:104-115`): if the first input grapheme is reverse video, not dim and not blank, and every other letter after it is dim and not reverse (and there is at least one such letter), the box reads as empty. This is Claude drawing its cursor on a suggestion.
  - In every other case the old rule applies unchanged. A reverse letter followed by normal text is typed text. Partly dim and partly normal text is still `cannot_read`. The moduledoc describes both changes.
- `test/fixtures/prompt_boxes/`: 21 new real captures and a "Round 4" section in `README.md` that says how each one was made.
- `test/foreman/prompt_box_ansi_test.exs`: four new tests.

Not changed: `PaneTyper`, `SessionTmux`, the queue, when or how the board types, the legacy `ChatPrompt` checks, and specs.

## Why the reverse cursor comes and goes

Claude 2.1.336 draws a reverse-video cursor only when its native terminal cursor is off. That depends on a remote setting, `tengu_native_cursor`. A fresh config has no cached value, so it draws the reverse cursor; that is what fm-jsa.5 saw. A config that has fetched the setting (Ryan's `~/.claude.json` has it on) uses the real terminal cursor and shows no reverse letter. To capture the reverse cursor on demand, I started scratch Claudes with `CLAUDE_CODE_DISABLE_FEATURE_FLAGS=1` (and `CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=true`, because suggestions are off when remote settings are off). So the board can meet both styles, and the reader now handles both.

## Acceptance (tickets/fm-jsa.9.md)

| Acceptance line | Evidence |
| --- | --- |
| The decoder strips OSC 8 sequences; a fixture from the real screen reads as an empty box | `test/foreman/prompt_box_ansi_test.exs:31` (fixture `claude-startup-link-ansi-joined`, fm-jsa.5's real screen with the link and a reverse `T`); `:82` (link text kept in the box, other escapes refused). Red on base: `evidence/red.log`. |
| A placeholder whose first grapheme is reverse video reads as a suggestion, not typed text | `prompt_box_ansi_test.exs:31`: real startup `Try …` (`claude-startup-cursor-ansi`, `-joined`), real next-prompt suggestions after a reply (`claude-suggestion-cursor-ansi`, `-joined`; `claude-next-suggestion-cursor-ansi`, `-joined`). Rule edges: `:65`. Typed text with the cursor at the start, middle and end stays typed text: `:48`. |
| No change for the existing fixtures | Every fixture file in the base, read as both `claude` and `pi`, on base code and on fixed code: 80 results, identical (`evidence/fixtures-base.txt`, `evidence/fixtures-fix.txt`). Existing tests unchanged and green. |

Brief extras:
- An empty box with only the cursor reads empty: `:31` (`claude-cursor-empty-ansi`).
- After typing the first letter of a suggestion, the ghost text goes away, so a typed letter with dim text after it was not seen. Cursor after the letter, and on it (Ctrl-A): both read `w` (`:48`, `claude-suggestion-cursor-prefix-*`). Native cursor: `claude-native-prefix-ansi` reads `b`.
- The new fixtures on base code and on fixed code are in `evidence/new-fixtures-base.txt` and `evidence/new-fixtures-fix.txt`. Only the seven cursor-on-suggestion screens change, from `cannot_read` to empty. All typed and empty contrast screens read the same before and after; they are regression guards, so they had no red test.

## Live proof (real scratch Claude 2.1.336)

Scratch tmux server `prompt-reader-scratch`, pane `%3`, Claude started with the reverse-cursor variables above. The box showed the real suggestion `write the todo app` with a reverse `w` (`evidence/live-pane-before.txt`). The script `/private/tmp/prompt-reader/e2e.exs` makes a session row in the test database (`foreman_test_prompt-readerprompt-reader`; it stops on any other name), queues one `message` with `QueuedNotes.enqueue`, and runs `QueuedNotes.run` once. Its tmux runner forces `-L prompt-reader-scratch`. It deletes its rows afterwards.

1. Base code (lib stashed): `box before: {:error, :cannot_read}`, queue `waiting: 1`, note `waiting`, nothing typed (`evidence/live-red-base.log`).
2. Fixed code: `box before: {:ok, ""}`, three paced `send-keys -l` chunks, read-back, Enter; queue `sent: 1`, note `entered`. Claude answered the queued text, not the suggestion (`evidence/live-green-suggestion.log`, `evidence/live-pane-after-send.txt`).
3. Own draft: I typed `My own draft, not for the board.` and pressed Ctrl-A (reverse `M`). Reader `{:ok, "My own draft, not for the board."}`, queue `waiting: 1`, nothing typed. The pane before and after is byte-identical (`evidence/live-green-draft.log`, `evidence/live-pane-draft-before.txt`, `evidence/live-pane-draft-after.txt`).

## Review against fe9f730 (Standards, Spec, Risk, run in turn)

### Standards
- Minor (fixed): the moduledoc and decoder comment said "OSC 8 links (ESC \ end)". Reworded to "OSC 8 links that end with ESC \ are read as their link text".
- No finding: the decoder keeps `{dim, reverse}` while it folds over tokens. This is a low-level decoder, not a stateful feature, so the house `Foreman.Fsm` rule does not apply (judgement call per the baseline).
- Tests use real fixtures through the public `PromptBox.read/2`. Built screens are only for rule edges and are named as such in the README. Compile with `--warnings-as-errors` and the format check pass.

### Spec
- All three acceptance lines are met (table above). Brief items met: OSC 8 stripped and other escapes still refused; reverse first letter with only dim after it reads empty; reverse followed by normal text reads typed; mixed reads `cannot_read`. One live proof each way.
- No scope creep: typing, the queue and the legacy checks are untouched.
- Partial against the brief: "each fixture gets a failing test before the fix". The contrast fixtures (typed text with cursor, empty cursor box, native screens) already read correctly on base by design, so their tests were green before the fix. The seven cursor-on-suggestion fixtures and the OSC 8 cases were red first (`evidence/red.log`: 3 failing tests).

### Risk
- **What it does:** two kinds of screen that used to be `cannot_read` can now be read: (a) screens with OSC 8 links ending in `ESC \`; (b) boxes whose first letter is reverse and not dim, with only dim letters after it. Nothing that was readable before reads differently.
- **Safety fact:** the only new `{:ok, ""}` result is a box whose letters are all dim except a reverse first letter. With the cursor on a letter of the user's own text, the text after the cursor is drawn normal, not dim. Typing the first letter of a suggestion also removes the ghost text. Proof level 5: real screens `claude-typed-cursor-start-ansi` and `claude-suggestion-cursor-prefix-home-ansi` read as typed text, and the live draft test held the message with a reverse `M` on screen.
- **Prior behaviour kept:** a box that is wholly dim was already read as empty before this change. The new rule extends that only by the single cursor letter.
- **OSC 8 removal cannot hide shown text:** a terminal shows the link text, not the URI. The pattern cannot cross another escape or a line break, because ESC and control characters are excluded. A link that is not closed, or has an escape inside it, still leaves an ESC and is refused (`prompt_box_ansi_test.exs:82`).
- **Callers of the tuple shape:** `PromptBox.Ansi.decode/1` has one caller, `prompt_box.ex:42` (grep). Existing fixtures are unchanged (proof level 4: `evidence/fixtures-*.txt`).
- **Open, low risk:** a Claude mode that draws the user's own typed text dim (none seen) would already have been read as empty before this change. A cursor on it does not add new exposure beyond that.

No Critical or Important findings. Results: Standards 1 Minor (fixed), Spec 0 (one partial note on red-first for contrast fixtures), Risk 0.

## Final gate

- `MIX_ENV=test mix compile --force --warnings-as-errors`: exit 0. `mix format --check-formatted`: exit 0. `python3 -B -m unittest discover -s test/scripts`: 24 tests OK (`evidence/gates.log`, `evidence/gates-final.log`).
- `mix foreman.hygiene` fails with `operator_path: 1`, from `tickets/fm-4sj.md`. That file is unchanged from base, and the base fails the same way (fm-jsa.5's `base-hygiene.log` too). My new files contain no operator path. Because `mix precommit` stops at hygiene, I ran its other steps one by one.
- Full suite (`mix test --max-cases 4`):
  - Base: 2330 tests, 27 failures (`evidence/base-fail.txt`).
  - After the fix: 2334 tests, 27 failures, `comm -3` empty (`evidence/full-final.log`, `evidence/full-final.comm`).
  - After the review fix (doc only): 28 failures. The extra one is `LockedReplyTest` "option keeps its prompt check inside the shared pane lock", a `Task.await` timeout on DB checkout under load. Alone it passed 3/3 (`evidence/locked-reply-rerun.log`). It does not use the prompt reader. The other 27 match the base and `/private/tmp/main-health/a.txt` (`evidence/full-final2.comm`, `evidence/full-final2-main.comm`).
- Touched suites: prompt_box, prompt_box_ansi, pane_typer, pane_typer_poll, guarded_delivery: 69 tests, 0 failures (`evidence/green.log`).

## Other things to know

- **Scratch Claude config:** Ryan's card answer was "new sessions are logged in just fine, maybe kill & resume it?". A new scratch config needed a login, so I killed that Claude (PID 14595). My scratch Claudes then used fm-jsa.5's already logged-in scratch config, `CLAUDE_CONFIG_DIR=/private/tmp/send-waits/claude-config`. They added a project entry and history for `/private/tmp/prompt-reader/claude-work` there. `~/.claude` was not used. My unused fresh config is `/private/tmp/prompt-reader/claude-config`.
- **Read-only capture from fm-jsa.5's scratch server:** `claude-next-suggestion-cursor-ansi` is a read-only `capture-pane` of fm-jsa.5's scratch Claude (`tmux -L send-waits-scratch`, pane `%7`, PID 34187). No keys were sent there. That server, its Claude, and fm-jsa.5's preview (PID 72696) are still running from that build; I did not stop them.
- **Startup dialog:** one scratch start showed the "Claude in Chrome extension detected" dialog. I took the default, "No, keep browser tools off".
- **Cleanup:** I stopped all my processes by PID: Claudes 89103, 57959, 14382 and 19560, and the attached client (script 93286, tmux client 93288, sleep 93285). Then I killed only the `prompt-reader-scratch` server (88971). Scratch files remain in `/private/tmp/prompt-reader/` (scripts, captures, test TMPDIR).
- **Possible new work (not filed):** the next-prompt suggestion and the reverse cursor depend on remote settings. If Claude adds another cursor style, such as an underline or a block on a blank, the reader will fail closed again. A cheap guard would be a periodic check that captures a fresh scratch Claude screen and runs `PromptBox.read` on it.
