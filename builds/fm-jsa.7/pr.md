## Summary

Seventh ticket of the epic "one safe way to type into a pane": `foreman send`, the command an agent uses to message another session.

```
foreman send <session> "<text>" [--timeout <s>] [--wait] [--json]
```

- **The board types, not the command.** The command puts one message in the board's queue and waits for its end state. The queue types it when the target is idle with an empty text box. Default hold: 60 s (1 to 3600).
- **Who may send to whom** is checked on the board. The board finds the sender the same way it does for an ask (the registered name, checked against the caller's pane).

  | Sender | May send to |
  |---|---|
  | A coordinator | Its own builds, and each other coordinator |
  | A build | Its own coordinator |
  | All other pairs, and a send to yourself | Refused |

- **The typed text starts with a tag:** `[foreman from <sender>; reply with: foreman send <sender> "<text>"]`. With the tag the text is 1 to 2000 bytes, one line.
- **`--wait`** also waits until the target is next idle or waiting, and prints that state.
- **Exit codes:** the delivery codes of the CLI spec, plus one for each end state of a message:

  | Code | End state | Was text typed? |
  |---|---|---|
  | 0 | sent, started | Yes |
  | 11 | sent, not started | Yes |
  | 12 | not entered | Possibly; do not send again |
  | 13 | expired | No |
  | 14 | session ended | No |
  | 15 | failed while typing | Possibly; do not send again |
  | 16 | cancelled | No |

- **A send is never kept for later.** If the board is down, the result is "not saved": nothing was queued or typed. A resend with the same request id gives the same message, not a second one.
- A new declared machine drives the command's polling. `foreman help send` and the generated CLI reference list the flags and codes.
- No migration and no page change.

## Evidence

- **Live, on a scratch board and a scratch tmux server:** a coordinator sent to its idle build (exit 0, the tagged text was in the pane); a busy build past the timeout gave exit 13, and nothing was typed after it became idle; each pair that is not allowed gave exit 4 with no message queued, also when a build used its coordinator's name; `--wait` printed "build-a is idle."
- The target in that run was a stand-in for Pi, not a real agent. A run with real agents is the epic's last check.
- Tests for each allowed and refused pair, each end state and its code, the text limits, and one message for each request id.
- 183 send, CLI and queue tests pass on the final tree in my own run.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This lets one agent put text in another agent's pane. The part to watch: the board token is the trust boundary, as it is for asks; the pair check stops mistakes, not a process that holds the token and sets its pane on purpose. `--wait` has no time limit of its own: it returns when the target is idle, waiting or ended.
