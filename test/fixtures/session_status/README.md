# Session status screens

These are unedited captures of real Claude Code 2.1.335 panes, taken on 2026-12-03.
All sessions ran in `/private/tmp/status-decide`, on the private tmux server
`status-decide-scratch`, at 120 columns by 40 rows. No live user session was read.
The server was stopped after capture.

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

Tests also derive changed-selection and ANSI-color variants from these captures.
Those variants are test inputs, not additional real captures.
