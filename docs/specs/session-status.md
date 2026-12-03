# Session status you can trust

Status: approved by Ryan on 2026-12-02 (card bc28af91). Draft epic: `draft:session-status` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, group A. Spec 2 of 5 from the herdr comparison.

## Goal

The board shows each session as working, idle or waiting on you within a few seconds of the change, from signals that mean that state, and a command explains why a session has the status it has.

## Why

Today the board decides "working" from tmux activity: any output counts as work, and "idle" shows only after 120 s without output. A spinner or a clock keeps a session "working". A Claude session the board did not launch has no hooks, so a permission dialog there never shows as "Waiting on you". A Pi build that stops at a prompt shows as working or idle until its coordinator runs `pi-wait`. Ryan cannot trust the Sessions page, so he looks at the terminals.

Success for Ryan: when the Sessions page says a session is idle or waits on him, that is true when he looks at the pane, and it became true on the page less than 10 s after it became true in the pane.

## Non-goals

- A "done, not yet seen" state, pins, sections, peek and keys. They are spec 4 (Sessions page polish).
- Notifications for a session that finishes. They are spec 4.
- Typing into a pane, or holding a message until a prompt is empty. That is spec 3 (safe send).
- Status for programs that are not Claude Code or Pi. They keep today's activity rule.
- Rules that are updated from a server, and rules for other agents (Codex, Cursor and so on).
- A change to the lifecycle machine's states or transitions. Only the code that fires its observed events changes.
- Anti-goal: a session marked "Waiting on you" because old output on its screen quotes a prompt. A false "waiting" is worse than a late one.

## Decisions

1. **Signal order (agent call).** For each live session, on each monitor tick, the first signal that applies decides:

   | Order | Signal | Applies to | Gives |
   |---|---|---|---|
   | 1 | A report from the agent (Claude hooks, the Pi extension), newer than the last screen change | Sessions that have hooks or the extension | working, idle, waiting (question, permission, usage limit) |
   | 2 | The live bottom of the screen shows that a turn runs: the footer under the prompt box has "esc to interrupt", or the line above the prompt box is the spinner line with its timer (`· Percolating… (2m 17s · …)`). This is a rule in the prompt rules file with the state working. A terminal title that starts with a spinner glyph (Braille block, or one of ◐◑◒◓) also counts; Claude Code shows that title only outside tmux. | Claude Code | working |
   | 3 | A prompt rule matches the live bottom of the screen | Claude Code | waiting, with a kind (permission or question) |
   | 4 | The prompt box is on screen, and no working rule and no prompt rule matches | Claude Code | idle |
   | 5 | The activity mark (today's rule), with the 120 s quiet time | All other programs, and a Claude or Pi pane whose screen shows no prompt box | working or idle |

   The harness comes from the session row; a row with no harness uses signal 5 only. The pane title and the pane's current command are added to the two listings the monitor already makes each tick (one for the default tmux server, one for the board's own server). Signals 2 to 4 apply only while the current command is not a shell: when the agent has exited to the shell, signal 5 applies. The board captures a pane's screen for signal 3 only when signal 2 did not apply and the title or the activity mark changed since the last capture.

   For signal 1 the board stores, per session, the last reported state, its counter and its time (decision 5). A report is used until the pane's title or activity mark changes after the report's time and gives a different answer two reads in a row; then the screen signals win until the next report.

2. **Prompt rules are data (agent call).** One rules file in the repo lists each known Claude Code prompt: an id, the state it gives, the kind, the region to look in (the last N non-empty lines, or the text after the last horizontal rule) and the patterns that must and must not match. The first set covers: a tool permission dialog, a Bash permission dialog, a question with options (AskUserQuestion), an MCP input request, and the plan-approval prompt. A rule matches only in its region, never in the scrollback. The file records the Claude Code version each rule was checked against. The existing empty-prompt check for replies stays a separate module; it is not changed here.

3. **Idle needs two reads; waiting and working need one (agent call).** A session goes from working to idle only when two ticks in a row give idle. Working and waiting apply on the first read. With the 3 s tick this puts idle at 6 s or less after the turn ends, against 120 s today.

4. **A screen prompt with no card (user: "Make a card", card 1a75283c, 2026-12-02; the details are agent calls).** When signal 3 gives waiting and the session has no open card, the board makes a session-waiting card with the reason the hooks use today: `permission` for a permission dialog, `input` for a question with options.
   - The card stores the pane, the pane's process and the id of the rule that matched. It closes when that rule has not matched for two reads in a row. It does not use today's whole-screen digest, because a redraw under the dialog would close it and the next tick would open a new one.
   - The card has a Focus terminal action and no answer box: the board does not type the answer for a rule-made card in this spec.
   - Sessions on the board's own tmux server have hooks, so signal 3 makes no card for them; the hook's card is the only one.
   - A session row with no project and ticket cannot hold a card today. For such a row the board shows "Waiting on you" on the Sessions pages and makes no card.

5. **Pi reports its own state (agent call).** The `foreman-wait` Pi extension exists and Pi does not load it. The build launcher (`pi-window`, in the skills repo) passes it to Pi for each build it starts, so no change to Ryan's Pi settings is needed. Today its "working again" report is refused by the board for builds, and it finds its session by window name, which fails for a build that runs in a pane of its coordinator's window. So the extension gets one new board command, `foreman session report --state working|idle|waiting [--kind question|permission|usage_limit] --seq <n>`, which finds the session by its registered name (`FOREMAN_SESSION`) and so works for window builds and pane builds. It reports working at the start of a turn, idle when a turn ends with nothing asked, and waiting with a kind. A waiting report makes the same card as today. Each report carries a counter that grows; the board ignores a report with a counter lower than the last one for that session. The command is not queued when the board is down: the extension stays silent and signal 5 applies. This closes fm-3c3.5.

6. **Lifecycle events (agent call).** The signals fire the events the machine already has:

   | Signal result | Event fired | Transition (unchanged) |
   |---|---|---|
   | working | `output_changed` | starting, idle → working; waiting on a usage limit → working |
   | idle, two reads | `quiet` | working → idle |
   | waiting, kind permission | `permission_prompt` | active → waiting on a permission |
   | waiting, kind question | `asked` | active → waiting on a question |
   | prompt gone after a permission | `prompt_cleared` | waiting on a permission → working |
   | prompt gone after a question | `last_card_closed` | waiting on a question → idle |

   Today only a card that opens or closes fires the four waiting events. The monitor also fires them from the signals, so a session with no card (decision 4, last point) still changes state.

   Rules, in Ryan's words:
   - A session that waits on you never shows as working or idle while its prompt is on screen.
   - A session with an open card shows "Waiting on you" (unchanged rule R2 of the Sessions spec).
   - Old output never makes a session wait.
   - A session the board cannot read keeps its last status and the detail page says the status is old.

7. **One write per change (agent call).** The monitor writes a session row only when its status or its evidence changes, not on each tick for each working session. Today a working session gets one row update on each tick where its output changed. The "output N ago" text on the session pages goes away; the evidence line (decision 8) and the time in the current state replace it. Writes for the board-launched sessions' own idle timer are not in scope.

   Data: the session row gets five new values: the last reported state, its counter and its time, and the signal and rule id that decided the current status.

8. **`foreman session explain <name>` (agent call).** It prints, for one live session: the status, the signal that decided it (order number and name), the rule id when a rule matched, the title, and the lines of the screen region the rule read. With `--file <screen.txt> --title "<title>" --harness claude` it runs the same decision on a saved screen and needs no board. With `--json` it prints the same fields as JSON. The session pages show the signal as the last part of the status line (see UI states).

9. **Saved screens are the tests (agent call).** Each rule has at least one saved real screen that must match and one that must not (for example the same dialog text quoted in a transcript). A new Claude Code layout is handled by adding a screen file and a rule, with no other code change.

## Change on 2026-12-03: the screen, not the title, tells working from idle

Found while building fm-w7e.2 (Ryan chose "Stop for signal redesign" on card d9785988): Claude Code 2.1.335 shows the busy mark in the terminal title only when it does not run in a multiplexer. In tmux the title starts with `✳` while a turn runs and while the session is idle, so the first version of signals 2 and 4 (spinner title = working, `✳` title = idle) showed a working session as idle. All of Ryan's sessions run in tmux.

What changed in decision 1: signal 2 is now a screen rule for a running turn, and signal 4 is "the prompt box is on screen and no rule matches". The `✳` title is no longer a signal. The stored signal names are `report`, `rule` (a prompt rule or the working rule, with its rule id), `screen` (idle from the prompt box), `title` (a spinner title, outside tmux only) and `activity`.

What this costs: the board must read the screen of a Claude pane on each tick while its activity mark changes, where the first version read it only when the title did not say working. One tmux capture per changing Claude pane per tick; no capture for a pane whose mark did not change and whose status is confirmed.

Checked on 2026-12-03 on 18 live Claude panes (shapes only): 17 idle panes had neither mark, and the one working pane had both.

## UI states (session detail page and Sessions tree rows, the status line)

Mockup: https://claude.ai/artifact/2zKujHQoZCm5LhRVi4BKXK

| State | Copy |
|---|---|
| Prompt rule matched | Waiting on you · <prompt name> · <time> ago · seen on screen |
| Screen, working | Working · [Round N ·] for <time> · screen |
| Screen, idle | Idle · for <time> · screen |
| Report from the agent | <Status> · <detail> · reported by the agent |
| Activity rule | Working · output <time> ago · activity rule |
| The pane could not be read | <Last status> · Status from <time>. The board cannot read this pane now. |
| Dead session | No evidence part, as today. |

For a card the board made from the screen, the next-step panel says "It shows a permission dialog." (or "It asks a question with options."), then "Answer it in the terminal. The board does not type this answer.", with one button: Focus terminal. The Idle badge gets the neutral fill; today it has none.

## Acceptance checks

- [ ] A Claude session that ends a turn shows Idle on the Sessions page within 10 s. Baseline: 120 s.
- [ ] A Claude session that starts a turn shows Working within 5 s.
- [ ] A Claude session that was started by hand in tmux and registered (no hooks) shows "Waiting on you" within 5 s of a Bash permission dialog, and leaves that state within 10 s after the dialog is answered in the terminal (two reads in a row must show no dialog; measured 6.2 s on 2026-12-03). Baseline: never waits.
- [ ] The same dialog text in the scrollback of an idle session does not make it wait (saved-screen test).
- [ ] A session whose only output is a spinner or a clock is not held in Working by that output when its screen shows an idle prompt box.
- [ ] A Pi build started by `pi-window` that shows a confirm prompt shows "Waiting on you" within 5 s with no `pi-wait` running. Baseline: working or idle.
- [ ] A Pi build that ends a turn with no question shows Idle within 10 s.
- [ ] A program that is neither Claude nor Pi behaves as today (activity rule, 120 s).
- [ ] `foreman session explain <name>` names the signal and, for a rule, prints the lines it matched. `--file` gives the same answer for a saved copy of that screen.
- [ ] For 10 working sessions over 5 minutes with no status change, the monitor makes no session row update. Baseline: one update per session per tick with output.
- [ ] From outside the code: for one hour of normal work, compare the board's status of 5 sessions with a human look at the panes at 12 random times; all 60 agree, or each difference has a named cause.

## Verification plan

- Seam 1 (new, pure): the decision function. Input: harness, title, screen text, last report, last mark. Output: status, signal, rule id. Tested with the saved screens. Highest value, no tmux needed.
- Seam 2 (existing): the monitor with a fake tmux runner, for the two-read idle rule, the one-write-per-change rule and the capture-only-when-needed rule.
- Seam 3 (existing): the lifecycle machine tests stay green without change.
- Seam 4 (existing): LiveView test for the evidence line states.
- Pi extension: its own state table test in the skills repo, plus one manual run of a real Pi build.
- Outside check: the one-hour comparison above, recorded in the build's evidence folder.
- UI evidence: `verify ui` screenshots of the session detail page at 1440 and 820, light and dark, before and after.

## Ask-first boundaries

- Any new state or transition in the session lifecycle machine.
- A monitor tick faster than 3 s, or a screen capture of every pane on every tick.
- A change to Ryan's Pi settings file or to Claude's settings.
- Making a card for a program that is not Claude Code or Pi.
- Removing the activity rule.

## Left to the builder

- The file format of the rules file and the exact patterns, proved by the saved screens.
- Whether Pi's terminal title carries a usable working signal; if a spike shows it does, it may be added as a signal after the report and before the activity rule.
- How the board stores the last evidence for a session.
- The wording of `explain` output.
