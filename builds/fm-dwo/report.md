# fm-dwo report: who sends the board its SIGTERM

## Cause

No board code sends the signal. Pi build sessions in other repos ran `pkill -f "mix phx.server"` (or `pkill -f "phx.server"`) to stop their own dev servers. `pkill -f` matches the whole argument list of every process the user owns. Two of the live board's processes match:

- `board-log.py`, whose arguments end with `mix phx.server`;
- the board's BEAM, whose arguments include `mix phx.server`.

The BEAM gets two TERMs: one from pkill and one that board-log.py forwards to its group. That is why board.log has two `SIGTERM received` lines at most stops. `board.sh` does not match, so it logs `exited (0)` and starts the board again. The scratch boards on 4848 and 4852 are `mix phx.server` too, so the 17:58 pkill stopped them as well.

**I checked one stop myself in the session file.** In `~/.pi/agent/sessions/--Users-ryanmessner-dev-work-brand-cms--/2026-12-07T22-29-55-616Z_60750c06-….jsonl`, the tool call at `2026-12-07T22:58:48.538Z` (17:58:48 local) starts with `pkill -f "mix phx.server"`. The board stopped at 17:59:13. I searched every Pi session for pkill and killall since 17:00. The table below lists each stop; I printed only the time and the command. The board exits 15 to 27 s after the command: that is its graceful shutdown under load.

| Board stop | Command (local) | Session folder | Command |
|---|---|---|---|
| 17:59:13 | 17:58:48 | brand-cms | `pkill -f "mix phx.server"` |
| 18:30:52 | 18:30:27 | brand-cms | `pkill -f "mix phx.server"` |
| 19:11:29 | 19:11:06 | brand-cms | `pkill -f "phx.server"` |
| 19:48:32 | 19:48:05 | brand-cms | `pkill -f "phx.server"` |
| 20:23:56 | 20:23:30 | brand-cms | `pkill -f "mix phx.server"` |
| 20:43:18 | 20:42:53 | `--Users-ryanmessner-dev-work-worktrees-lookout-up-check--` | `pkill -f "mix phx.server"` |
| 20:45:10 | 20:44:55 (sent again 20:45:00) | lookout-up-check | `pkill -f "mix phx.server"` |

So 7 of 7 exits in board-wrapper.log are explained, including 20:45:10, which came after the coordinator's list. The 1 s ring could not see pkill: it exits in milliseconds.

The live pattern match, read-only (20:36): `pgrep -f 'mix phx.server'` and `pgrep -f 'phx.server'` both return 89097 and 89100. 89097 is the live board-log.py and 89100 the live BEAM.

## Reproduced on a scratch board

I started a board the way board.sh does: `board-log.py <log> mix phx.server` on PORT 4854, `FOREMAN_ROLE=all`, a scratch DB, and stub devserve/gh/pi/claude. I took the PIDs `pgrep -f 'mix phx.server'` returns, kept only my scratch board's, and sent each one TERM, which is what pkill does. The board stopped with 2 `SIGTERM received` lines, the same as live. I never ran pkill itself.

## Board code ruled out

- **`timeout`**: in OTP 27.3.4.14 (the live board's version) and OTP 29, each `Port.open`/`System.cmd` child runs in its own session (pgid = pid). When `timeout` signals "its group", only its own child gets the signal. I tested a child that ignores TERM, as devserve does while it holds its lock: it was killed after 4 s (exit 137), and the BEAM stayed up.
- **The board's other outside programs**: on the scratch board, `erl_child_setup`, mac_listener, inet_gethost, tailwind and esbuild all lead their own groups. `SessionProcess` signals only a recorded agent PID, and the pane root, after checking their identity. devserve signals only its own launcher PID and its own app's group.

None of these can reach the board.

## Guard proposals (Ryan's files; not edited)

**Pi house-guard package.** Add a block rule that matches the bash command text:

```
(^|[\s;&|(`])(pkill|killall)\s
|(^|[\s;&|(`])kill\s+(-\S+\s+)*(\$\(|`)\s*(pgrep|pidof|lsof)\b
```

Message:

> Pattern kills stop other sessions' servers and the live board (fm-dwo). Stop only your own process, by PID. Keep `$!` when you start it, or use `lsof -tiTCP:<your port> -sTCP:LISTEN`. Check it with `ps -p <pid> -o pid=,lstart=,comm=`, then run `kill <pid>`.

A narrower rule refuses only pattern kills whose pattern contains `phx.server`, `beam`, `beam.smp`, `mix` or `elixir`:

```
(pkill|killall)\b[^;&|]*(phx\.server|beam(\.smp)?|\bmix\b|elixir)
|kill\s+(-\S+\s+)*(\$\(|`)\s*(pgrep|pidof)\b[^)`]*(phx\.server|beam(\.smp)?|\bmix\b|elixir)
```

I recommend the broad rule. The lookout builder also ran `pkill -f "http.server 5301"`, which has the same fault.

**Claude Code PreToolUse hook (matcher `Bash`).** Apply the same regex to `tool_input.command`. On a match, print the same message to stderr and exit 2.

**Build briefs, and AGENTS.md in the work repos (brand-cms, lookout).** Add: "Stop processes by PID only. Never `pkill -f`, `killall` or a pattern kill."

**Can the board protect itself?** Only in part. One option: board.sh starts the board with a mix task that does not have "phx.server" in its name, for example a `mix foreman.board` task that runs `phx.server`. A scratch board started that way survived the real 20:42:53 pkill that stopped the live board. But `pkill -f beam` or `killall beam.smp` would still stop it. The guard is the fix. I removed my trial of that task as you asked, so there is **no code change**: the worktree has no diff against 3deef75.

## Gate

- Base suite: 2694 tests, 27 failures, the same as `/private/tmp/main-health/a.txt` (`comm -3` is empty).
- The worktree has no diff, so nothing else needs to run.

## Processes I started and stopped (all by PID)

| Run | Wrapper | BEAM | Stopped |
|---|---|---|---|
| Scratch board, reproduction | 53041 | 53045 | by the reproduction TERMs |
| Trial | 59257 | 59261 | TERM to the wrapper |
| Soak 1 | 99195 | 99219 | TERM to the wrapper |
| Soak 2 | 11981 | 11985 | TERM to the wrapper |

- The test runs and the `elixir` experiments ended on their own.
- No tmux server was started.
- Port 4854 is free.
- No live process was signalled.
- The scratch DB `foreman_board_stops_preview` was left in place.
- `_build/dev` in this worktree was rebuilt on mixed OTP versions. Run `mix deps.compile idna --force` under OTP 27 before running a dev board from this worktree again.
