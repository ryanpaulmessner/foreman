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
# %{status: :idle, kind: nil, signal: :title, rule_id: nil, matched_lines: []}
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
`:rule`, and `:activity`. Only a waiting result has a kind. Only a rule result has
a rule id and matched lines. Those lines are the full region the rule read,
without ANSI CSI codes or blank lines.

A stale report lets this function return a screen candidate. The monitor must
retain the reported status until two reads give a conflicting screen answer.
The monitor also owns two-read idle confirmation. This ticket does not wire
those decisions into the monitor.

## Rules

`priv/session_status_rules.json` is an ordered list. Each rule records its id,
state, kind, Claude Code version, region, required patterns, and forbidden
patterns. The rules compile into the module and the escript. A rule change needs
a rebuild, not a new parser branch.

Regions are either `last_non_empty_lines` with a count, or
`after_last_horizontal_rule` set to true. Horizontal rules contain at least
three solid `─` characters. Dashed diff fences do not split a dialog. No solid
boundary means an empty region for the second form.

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
