# Prompt-box screens

Captured on 2026-12-03 from real clients in the isolated tmux server
`box-reader-scratch`, at 120 columns by 70 rows. No live session was read.

- Claude Code: `2.1.335 (Claude Code)` (`claude --version`), Fable 5.2.
- Pi: `1.0.0` (`pi --version`), `openai-codex/gpt-6-astra`.
- Working folders: `/private/tmp/box-reader/claude` and `/private/tmp/box-reader/pi`.
- Claude launch: `claude --setting-sources "" --strict-mcp-config`.
- Pi launch: `pi --no-session --model openai-codex/gpt-6-astra`.
- Launches unset `FOREMAN_SESSION` and `FOREMAN_PARENT`.

The round-1/2 screens have two files: `<name>.txt` from
`tmux -L box-reader-scratch capture-pane -p -t <pane>`, and
`<name>-joined.txt` from the same command with `-J`. All captures are unchanged,
including trailing empty rows. These clients wrap editor rows themselves:
`-J` does not join those rows. The reader joins them with spaces.

**Current capture contract:** Claude requires `capture-pane -p -e` (optionally
`-J`). Without styles, visible text could be a dim suggestion rather than a draft,
so the reader refuses all nonempty plain Claude input. An empty plain box can
still be read. Pi continues to use plain `capture-pane -p`, optionally `-J`.
Round 3 adds the styled Claude captures below.

## Captures

| Name | How it was reached | Reader result | Old empty check |
| --- | --- | --- | --- |
| claude-empty | Fresh session with initial prompt `Say OK only.`; after the answer, Escape dismissed the auto-mode setup notice | Empty | Ready |
| claude-short | `send-keys -l 'Check the reader, not the sender.'`, no Enter | Cannot read without styles | Busy |
| claude-long | Fresh session; typed `long-draft.txt` in 20-character `send-keys -l` chunks, 80 ms apart; no Enter | Cannot read without styles | Busy |
| claude-permission | Initial workspace trust dialog, before accepting the scratch folder | Cannot read | Busy |
| claude-question | Fresh session with `--permission-mode default`; asked `Use AskUserQuestion to ask which fixture to check, with options Empty prompt and Short draft. Do not do any other work.` | Cannot read | Busy |
| claude-collapsed | Fresh session; sent all of `long-draft.txt` in one `send-keys -l` call; no Enter | Cannot read | Busy |
| pi-empty | Fresh session, no input | Empty | Ready |
| pi-short | `send-keys -l 'Check the reader, not the sender.'`, no Enter | Short draft | Busy |
| pi-long | Fresh session; all of `long-draft.txt` in one `send-keys -l` call; no Enter | Long draft | Busy |
| pi-permission | Scratch extension's `/capture-permission` command called Pi's real `ctx.ui.confirm` | Cannot read | Busy |
| pi-question | Separate fresh session; scratch extension's `/capture-question` called Pi's real `ctx.ui.select` | Cannot read | Busy |
| pi-picker | Separate fresh session; `/model` opened the built-in model picker; no model selected | Cannot read | Busy |
| pi-working-empty | Round 2: fresh Pi without extensions, while answering `Run only the bash command sleep 20, then reply OK.` | Empty | Busy |
| pi-working-draft | Same running turn; `send-keys -l 'Check the reader while work continues.'`, no Enter | Draft | Busy |

The Pi dialogs were rendered by Pi, not printed imitations. The scratch extension
was loaded with `-e /private/tmp/box-reader/dialogs.ts`. It made no model calls
and performed no file or command action. Its source was:

```typescript
export default function (pi) {
  pi.registerCommand("capture-permission", {
    description: "Show a real permission dialog without executing a command",
    handler: async (_, ctx) => {
      await ctx.ui.confirm("Allow tool call?", "Read the scratch fixture file?");
    },
  });
  pi.registerCommand("capture-question", {
    description: "Show a real question with options",
    handler: async (_, ctx) => {
      await ctx.ui.select("Which fixture should be checked?", [
        "Empty prompt", "Short draft", "Long draft",
      ]);
    },
  });
}
```

`long-draft.txt` is the exact 1900-byte input, without a final newline. It was
made by joining `Check item NNN before sending the next note.` for 001 through
045 with spaces, then taking the first 1900 bytes. Neither long draft was submitted.
All scratch processes were stopped by PID and only the scratch server was removed.

## Round 2: working border and longer footers

The two working screens were captured on 2026-12-03 at 120×70, in
`/private/tmp/box-reader/pi-r2`, using Pi 1.0.0 and
`pi --no-session --model openai-codex/gpt-6-astra --no-extensions`.
Extension discovery was disabled for these two captures to keep the requested
model and the standard working indicator. An earlier scratch attempt with the
usual extensions did not show the labelled border and is not a saved fixture.
No personal configuration was changed.

After submitting the short sleep request, the captures were taken while Pi
showed `── ⠙ Working ─…` (empty) and `── ⠸ Working ─…` (draft). The draft was
never submitted. Both plain and `-J` captures are unchanged real output.
The labelled line is a top border only, not a bottom border and not input.
The old readiness check still refuses these working screens.

The regression tests also build screens with five and six footer lines from
real empty and draft captures for both clients. They replace only the footer
with a working-folder line, model usage, a continued status line and task lines.
The same helper tests the twelve-row search boundary and extended-footers on
dialogs and pickers. Separate built screens place both Markdown `---` and its
rendered `─` rule above the input; neither becomes input or displaces its border.
These built edge cases are in `test/foreman/prompt_box_test.exs`, not represented
as real captures.

## Round 3: styled Claude input and suggestions

Captured on 2026-12-03 in `/private/tmp/box-reader/claude-r3`, at 120×70,
with Claude Code 2.1.335 and the same Claude launch flags. All `-ansi.txt` files
use `capture-pane -p -e`; `-ansi-joined.txt` adds `-J`.

| File stem | How it was reached | Reader result |
| --- | --- | --- |
| claude-permission-ansi | Workspace trust dialog on first access to the fresh scratch folder | Cannot read |
| claude-placeholder-ansi | Startup `Try "edit <filepath> to…"` placeholder before any typing | Empty |
| claude-short-ansi, claude-short-ansi-joined | Literal short draft, no Enter | `Check the reader, not the sender.` |
| claude-long-ansi, claude-long-ansi-joined | The same 1900-byte draft, in 20-character literal chunks 80 ms apart, no Enter | Long draft |
| claude-empty-ansi | After the first short turn, before a suggestion appeared | Empty |
| claude-suggestion-ansi, claude-suggestion-ansi-joined | Real `go ahead and build it` suggestion after the third short turn | Empty |
| claude-suggestion-plain | Same suggestion captured without `-e` | Cannot read |
| claude-suggestion-prefix-ansi | Typed `go ahead` into that suggested box, without Tab or Enter | `go ahead` |

The three short turns were:

1. `Suggest one name for a tiny weather app. Reply with just the name.`
2. `Write a two-line Python function that adds two numbers. Do not use tools.`
3. `Give a short plan for a CLI todo app in Python. Do not write files or use tools.`

The third turn produced the real suggestion; no fallback fabrication was needed.
Its input row, written with escaped bytes for clarity, is:

```text
ESC[39m❯ U+00A0 ESC[2mgo ahead and build itESC[0m
```

There are no literal spaces around `U+00A0` in the capture; it is the separator
after the prompt glyph. The short/long typed drafts use `ESC[39m❯ U+00A0` followed
by normal, non-dim text. Typing the matching prefix `go ahead` removed the whole
ghost suggestion. No mixed typed-plus-dim completion was observed in this session.
The test suite builds that byte pattern explicitly and refuses the mixed box:
Enter might accept the completion too, and that behavior was not observed here.
It also checks wrapped dim text,
SGR resets, colour channel values of 2, and ambiguous or unsupported styles.
These built cases are not claimed as real screens.

The unchanged legacy checks refuse the plain suggestion (`idle? == false`,
`prompt_ready == {:error, :prompt_busy}`). They also refuse the styled captures:
they do not decode SGR at all. The new reader is intentionally distinct from
those readiness checks.

## Limits for the sender ticket

A fast, long Claude paste can become `[Pasted text #N]`. The screen no longer
contains the pasted text. The reader returns cannot read; a sender must not
press Enter on that result. The paced capture proves reading visible long text,
not that today's one-call sender can read every long paste back.

A capture must show both borders and the complete input. Truncated input,
unsupported layouts, and opaque paste markers are not a basis for pressing Enter.
Whitespace comparison is not byte comparison; case and non-whitespace characters
remain significant. Reading a box does not prove that the session is idle.

**Enter hazard:** an empty typed buffer with a Claude suggestion is not an inert
box: Enter can accept and submit the suggestion. `{:ok, ""}` means no typed draft,
not that Enter is harmless. The sender must type its intended message, capture
with `-e` again, compare the non-dim typed text, and only then consider Enter.
This ticket changes neither readiness checks nor keystrokes.

## Round 4: Claude 2.1.336 cursor and OSC 8 link (fm-jsa.9)

Captured on 2026-12-04 with Claude Code `2.1.336 (Claude Code)` in the isolated
tmux server `prompt-reader-scratch`, folder `/private/tmp/prompt-reader/claude-work`,
80×23 with one attached client. Launch:
`claude --model sonnet --setting-sources "" --strict-mcp-config` with a short
system prompt and `CLAUDE_CONFIG_DIR` set to a scratch folder. All files use
`capture-pane -p -e`; `-joined` adds `-J`. The files are unchanged.

Claude 2.1.336 draws its own cursor as a reverse-video character (`ESC[7m`)
when its native terminal cursor is off. That is a remote setting
(`tengu_native_cursor`), so a fresh config draws the reverse cursor and a config
with the setting on does not. To capture the reverse cursor on demand, the
cursor captures set `CLAUDE_CODE_DISABLE_FEATURE_FLAGS=1`; the suggestion
captures also set `CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=true`, because
suggestions are off when remote settings are off. The `native` captures use no
extra variables and show no reverse cursor.

| File stem | How it was reached | Reader result |
| --- | --- | --- |
| claude-startup-link-ansi-joined | fm-jsa.5's real screen (`builds/fm-jsa.5/evidence/live-screen.txt`, `-p -J -e`, 160 columns): startup notice with an OSC 8 link, and `Try …` with a reverse `T` | Empty |
| claude-startup-cursor-ansi | Fresh start, reverse cursor: `Try "edit <filepath> to…"` with a reverse `T` | Empty |
| claude-suggestion-cursor-ansi | Next-prompt suggestion `write the todo app` after the three round-3 turns, reverse `w` | Empty |
| claude-next-suggestion-cursor-ansi | fm-jsa.5's scratch Claude (`tmux -L send-waits-scratch`, pane `%7`, read-only capture): suggestion `Reply with one short line…` after a reply, reverse `R` | Empty |
| claude-suggestion-cursor-prefix-ansi | Typed `w` into that suggested box: the ghost text goes away, cursor is a reverse space | `w` |
| claude-suggestion-cursor-prefix-home-ansi | Then Ctrl-A: cursor on the typed `w`, nothing dim after it | `w` |
| claude-cursor-empty-ansi | Empty box with remote settings off: only a reverse space | Empty |
| claude-typed-cursor-end-ansi | Typed `Check the cursor reader.`, cursor after the text | Typed text |
| claude-typed-cursor-middle-ansi | Then seven Left keys: reverse `r` in the middle | Typed text |
| claude-typed-cursor-start-ansi | Then Ctrl-A: reverse `C` on the first letter, normal text after it | Typed text |
| claude-native-suggestion-ansi | No extra variables: suggestion `build it`, dim, no reverse cursor | Empty |
| claude-native-prefix-ansi | Typed `b` into that box: the ghost text goes away | `b` |

The OSC 8 link ends with `ESC \`. The decoder removes OSC 8 sequences of that
form and keeps the link text; every other escape, including OSC 8 ended by BEL,
is still refused. A reverse-video first letter with only dim letters after it is
the cursor on a suggestion. A reverse letter followed by normal text is typed
text. Partly dim and partly normal text is never empty. In both cursor modes,
typing the first letter of a suggestion removed the whole ghost text, so a typed
letter with dim text after it was not seen.
