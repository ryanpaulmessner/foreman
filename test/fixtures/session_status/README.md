# Session status screens

These are unedited captures of real Claude Code 2.1.335 panes, taken on 2026-12-03.
The original dialog sessions ran in `/private/tmp/status-decide`, on the private
tmux server `status-decide-scratch`, at 120 columns by 40 rows. Round-2 screens
are described below. No live user session was read. Scratch servers were stopped
after capture.

Each `.title` file records the pane title. `manifest.json` records the version,
pane, expected rule, and negative screen for each positive screen.

The capture commands were:

```sh
tmux -L status-decide-scratch capture-pane -p -J -t <pane> > <screen>.txt
tmux -L status-decide-scratch display-message -p -t <pane> '#{pane_title}' > <screen>.title
```

The initial version probe returned 2.1.334. Claude updated before the dialog
session started. Both dialog sessions displayed 2.1.335 in their startup banner.

| Screen | How the real dialog was opened |
|---|---|
| `tool_permission.txt` | In manual permission mode, ask the Write tool to create `demo.txt` containing `hello`. Capture before approval. |
| `bash_permission.txt` | After approving the write, ask Bash to run `printf status-capture > bash-demo.txt`. Capture before approval. |
| `question.txt` | Ask Claude to use AskUserQuestion for a color, with Blue and Green as the two choices. Capture before answering. |
| `plan_approval.txt` | Ask Claude to enter plan mode, plan adding `world` to `demo.txt`, and call ExitPlanMode without implementing. Capture before rejecting the plan. |
| `quoted_idle.txt` | Ask Claude to quote the previous dialog labels without tools, then end its turn. Capture the idle editor below those quotations. |
| `mcp_tool_permission.txt` | Ask Claude to call a scratch MCP server's `choose_color` tool. Capture its tool permission before approval. |
| `mcp_input.txt` | Approve the tool. The server sends `elicitation/create` with a required string enum `color`, choices `blue` and `green`. Capture the input request before cancelling. |
| `mcp_quoted_idle.txt` | Ask Claude to quote the MCP request text and controls without tools, then end its turn. Capture the idle editor. |

The manual session used `--safe-mode --setting-sources '' --strict-mcp-config
--permission-mode manual`. The MCP session omitted safe mode and passed only the
scratch server through `--mcp-config`. Both used a scratch `CLAUDE_CONFIG_DIR`.
Neither loaded user hooks or changed user settings.

## Round-2 screen signals

These captures used Claude Code 2.1.335 in `/private/tmp/status-monitor/claude-work`,
with a separate Claude config, no Foreman hooks, and tmux server
`status-monitor-scratch`, pane `%0`. Capture used `capture-pane -p`; most screens
are 120 × 45. Titles were sampled on that pane after the turns; working and idle
both kept the same star prefix. No title is used to label these screens idle.

| Screen | What was running |
|---|---|
| `working_spinner.txt` | A plain 500-word answer streaming; the footer says `esc to interrupt`. |
| `working_tool.txt` | Foreground Bash `sleep 10`; spinner timer and interrupt footer. |
| `working_timer_only.txt` | Foreground readiness-file wait, resized to 30 × 45. Only the spinner timer is complete; the footer is truncated and the token count is absent. |
| `idle_after_turn.txt` | The empty prompt after the first answer. |
| `idle_suggestion.txt` | The initial prompt with grey suggestion text. |
| `idle_background_agent.txt` | A requested subagent computing domino tilings. Claude backgrounded it and ended the foreground turn; the prompt is idle, with the agent listed below it. |
| `idle_background_shell.txt` | A background Bash loop printing `date` every two seconds; the footer shows one shell and no interrupt control. |
| `quoted_interrupt_idle.txt` | An idle prompt below a reply quoting `esc to interrupt`; the clock shell still runs. |
| `bash_permission_report_hint.txt` | Manual permission prompt for a scratch-file write, including the optional report-unwanted-prompt footer. |

The real-board probe held a readiness file absent for 65 seconds, then created
it. The foreground command was `until test -f <scratch-file>; do sleep 2; done`,
with a 120-second timeout. The final probe kept Working through a 66-second
turn, including 20 seconds at 30 columns. The earlier narrow capture exposed
and fixed the timer-without-token-count case.

Tests also derive changed-selection and ANSI-color variants from these captures.
Those variants are test inputs, not additional real captures.

## Long queued message

`long_prompt_box.txt` is a styled `capture-pane -p -e` from Claude Code 2.1.335,
recorded on 2026-12-03 in `msg-queue-scratch`, pane `%2`, at 120 by 69.
The prompt holds a 1900-byte queued message without Enter. Its top border lies
outside the last twelve nonempty rows. The status reader formerly fell back to
activity and marked the agent working while the board typed. The regression
requires idle from screen evidence. No draft was deleted or submitted after this
failed attempt. The scratch process was stopped by PID.
