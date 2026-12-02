# Ticket breakdown: Session status you can trust

Spec: `docs/specs/session-status.md` (approved 2026-12-02). Design pack: `docs/specs/session-status.design.md`. Draft epic: `draft:session-status`.

Nothing is published yet. Each ticket is one Pi build in its own worktree.

## Tickets

1. **The status decision as one function, with saved screens**
   - Blocked by: none.
   - Delivers: one pure function that takes the harness, the terminal title, the screen text, the last agent report and the activity mark, and returns the status, the signal and the rule id. The prompt rules file with the first rules (tool permission, Bash permission, question with options, MCP input, plan approval). Saved real screens: for each rule one that must match and one that must not. `foreman session explain --file <screen> --title <title> --harness claude` runs it with no board. Nothing on the board changes yet. Covers decisions 1, 2, 9 and the offline half of 8.

2. **The monitor uses the decision for Claude sessions**
   - Blocked by: 1.
   - Delivers: the pane title and current command in both pane listings; a screen capture only when it is needed; idle after two reads; the five new columns; one row write per change; the lifecycle events fired from the signals, also for a session with no card. After this ticket the Sessions pages show idle about 6 s after a Claude turn ends. Covers decisions 1, 3, 6, 7 and the Data part of the pack.

3. **A card for a prompt the board sees on screen**
   - Blocked by: 2.
   - Delivers: a session-waiting card when a prompt rule matches and the session has no open card: reason permission or input, tied to the pane, its process and the rule id; closed after two reads without a match; Focus terminal and no answer box; none for sessions on the board's own tmux server; none for a row with no project and ticket. Covers decision 4.

4. **The status line says which signal decided, and `foreman session explain <name>`**
   - Blocked by: 3.
   - Delivers: the new status line on the session detail page and the Sessions tree rows, with every state in the spec's table; the next-step panel for a rule-made card; the neutral fill for the Idle badge; `foreman session explain <name>` for a live session. `verify ui` at 1440 and 820, light and dark, before and after. Covers decision 8 and the UI states.

5. **The board takes status reports from an agent**
   - Blocked by: 2.
   - Delivers: the command `foreman session report --state ... [--kind ...] --seq <n>`, found by the registered session name so it works for window builds and pane builds; a report with a lower counter is ignored; a waiting report makes the same card as today; the report is signal 1 in the decision. Covers the board half of decision 5.

6. **Pi builds report their state (skills repo)**
   - Blocked by: 5.
   - Delivers: the `foreman-wait` Pi extension uses `foreman session report` (working at turn start, idle at turn end with nothing asked, waiting with a kind), with its counter; `pi-window` loads the extension for each build it starts. Filed in the skills repo (`sk-`) and attached to this epic. Closes fm-3c3.5. Covers the Pi half of decision 5.

7. **One hour against the real panes**
   - Blocked by: 4, 6.
   - Delivers: the outside check: for one hour of normal work, the board's status of 5 sessions against a look at the panes at 12 random times, 60 comparisons, each difference with a named cause. Evidence in the ticket's folder. Also the two timing checks on real sessions (idle within 10 s, waiting within 5 s).

## Order

1 → 2 → 3 → 4, with 5 → 6 in parallel after 2, then 7.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
