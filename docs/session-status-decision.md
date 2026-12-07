# Session status decision

`Foreman.SessionStatus.decide/1` returns a status candidate for one observation.
It does not read tmux, the database, files, or the clock. It does not change the
board or the session lifecycle.

## Input and result

```elixir
Foreman.SessionStatus.decide(%{
  harness: "claude",
  title: "✳ Example",
  command: "claude",
  screen: screen,
  report: nil,
  activity: %{mark: "42", at: 1_000},
  title_changed_at: 1_000,
  now: 1_119
})
# %{status: :idle, kind: nil, signal: :screen, rule_id: nil, matched_lines: []}
```

Times are seconds on one caller-supplied clock. Fractional seconds are allowed.
`activity.at` is the last change time, not the last poll time. The caller compares
activity marks. `title_changed_at` is optional and defaults to `activity.at`.

A report is `nil` or `%{state: :working | :idle | :waiting, kind: nil |
:permission | :question | :usage_limit, seq: non_neg_integer, at: seconds}`.
The caller rejects old sequence counters before passing the last accepted report.
A report wins only when its time is newer than both screen-change times.

The result always has `status`, `kind`, `signal`, `rule_id`, and `matched_lines`.
Statuses are `:working`, `:idle`, and `:waiting`. Signals are `:report`, `:title`,
`:rule`, `:screen`, and `:activity`. Only a waiting result has a kind. Only a rule result has
a rule id and matched lines. Those lines are the full region the rule read,
without ANSI CSI codes or blank lines.

A stale report lets this function return a screen candidate. The monitor must
retain the reported status until two reads give a conflicting screen answer.
`Foreman.SessionMonitor` keeps this history between calls to
`Foreman.Sessions.reconcile/2`. `SessionStatusConfirmation` confirms idle, an
absent prompt, and a conflicting report answer. Activity-only fallback keeps its
120-second threshold. Read errors preserve history; ended sessions lose their
cache entries.

The monitor stores `status_signal` (`report`, `title`, `rule`, `screen`, or `activity`) and
`status_rule` (the matched rule id, otherwise null) with lifecycle changes.
`report_state`, `report_seq`, and `report_at` are nullable and reserved for report
ingestion. Stored report states are `working`, `idle`, `waiting.permission`,
`waiting.question`, and `waiting.usage_limit`; the suffix supplies the decision
function's kind. No report endpoint is added here.

Screen caches and activity times stay in monitor memory between status changes.
A monitor restart starts new confirmation reads. The row's output mark and time
are saved only with a status or evidence change, not for every output byte.

## Signal order

1. A fresh agent report.
2. A working rule on the live screen, or a spinner title outside tmux.
3. A waiting prompt rule.
4. A prompt box, with no working or waiting rule: idle after two reads.
5. Activity, with the existing 120-second quiet time.

The `✳` title is not an idle signal. Claude Code 2.1.335 keeps that title
while working in tmux. A missing prompt box falls back to activity.

The monitor captures a Claude screen when its activity mark changes, its last
decision was working, or confirmation is pending. Confirmed idle and waiting
reuse the screen while the mark stays unchanged. Title changes alone do not
cause a capture. A shell command bypasses Claude screen rules.

## Rules

`priv/session_status_rules.json` is an ordered list. Each rule records its id,
state, kind, Claude Code version, region, required patterns, and forbidden
patterns. The rules compile into the module and the escript. A rule change needs
a rebuild, not a new parser branch.

Regions are either `last_non_empty_lines` with a count, or
`after_last_horizontal_rule` set to true. Horizontal rules contain at least
three solid `─` characters. Dashed diff fences do not split a dialog. No solid
boundary means an empty region for the second form.

Working rules read `prompt_footer` or the last `above_prompt` non-empty lines.
Both require the last two plain rule lines within the bottom 12 non-empty
lines, with `❯` on the first row between them. Suggestion text is allowed.
The footer rule matches `esc to interrupt`; the other matches a spinner with
a running timer, including narrow terminals that omit token counts. Quoted
interrupt text above an idle box does not match the footer rule.

[The saved screens](../test/fixtures/session_status/README.md) record the real
capture procedure and the match and no-match pairs for every rule.

## Offline explain

```sh
./foreman session explain \
  --file test/fixtures/session_status/bash_permission.txt \
  --title '✳ Example' --harness claude --json
```

The command needs no board, tmux server, or project configuration. Text and JSON
output include the decision fields, title, and signal order number. Invalid
arguments or an unreadable file return exit code 1.

`--command` defaults to the harness name. Passing `--command zsh` excludes title
and prompt-rule signals. Without an activity history or report, offline explain
uses a fresh activity observation. Its activity fallback is therefore working.
A live-session name is not supported in this ticket.
