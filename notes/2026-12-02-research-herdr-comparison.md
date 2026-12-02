# foreman and herdr: feature comparison and ideas to take

Date: 2026-12-02. Asked by Ryan: compare foreman with herdr (github.com/herdrdev), take their polish and good ideas, keep our tight CLI and tmux integration.

## Sources and limits

- herdr: shallow clones of `herdr` (terminal app, release 0.9.5), `herdr-core` (`hc`, the runtime without a UI), `herdr-app` (desktop app) and `herdr-layout-examples`, read on 2026-12-02. Nothing was built or run.
- foreman: `~/dev/foreman` at `605db47`, plus the dispatch scripts and the Pi extensions.
- Four read-only research passes made the inventories. The coordinator checked only these items against the source: foreman's 3 s poll and 120 s quiet rule, herdr's Claude title rule, the fact that our tmux panes show Claude's `✳` title, and that the `foreman-wait` Pi extension is not in the Pi package list. Treat the other details as reported, not verified.

## What herdr is

herdr is a terminal runtime. It replaces tmux: it owns the terminals, keeps them alive, shows which agent is working or blocked, and gives agents a CLI to start and prompt other agents. It has three products: a terminal UI, a headless core (`hc`) and a desktop app.

herdr is not a work board. It has no tickets, no stages, no approval cards, no question cards, no PR flow and no weekly view. The overlap with foreman is the session layer only.

## Comparison

| Area | herdr | foreman today | Who is ahead |
|---|---|---|---|
| Terminals | Its own runtime; terminals survive a server restart and update | tmux; panes survive a board restart | Equal for our use. We keep tmux. |
| Working or idle | Claude: terminal title and screen rules, checked every 300 ms, with a debounce. Pi and five others: the agent reports its state. | tmux activity fingerprint every 3 s. Idle shows after 120 s without output. A spinner or clock counts as work. | herdr, by a lot |
| Blocked (needs a human) | Strict screen rules for known prompts (Claude), or the agent reports it (Pi) | Cards only: Claude hooks for board-launched sessions, `foreman ask`, or a coordinator that reads `pi-wait`. A Pi build at a prompt with no card shows as working or idle. | herdr for detection. foreman for what happens next (the card). |
| "Done, not yet seen" | A separate state. It clears only when the window is in front and the output is on screen. Mark unread exists. | No seen model. "In review" covers builds with a report only. | herdr |
| Session list | Sections: Pinned, Needs you, Done, Working, Idle. Idle is folded. Stable order. Time in state. Pin. Workers nest under parents and a blocked child opens the fold. | Tree and grid, a Waiting on you strip, 6-line excerpts in the grid | herdr on polish. foreman has the excerpts. |
| Look at a session without leaving | Peek overlay with a one-line header and a Keep button. Session ids in terminal text are links. | Session detail page with live output (1 s). No overlay. | herdr |
| Send text to an agent | One input queue per terminal. Holds the text while a human types (up to 60 s), needs 3 s of quiet, replays human keys typed during the send. Refuses a blocked target. Returns whether the target started. | Checks the screen for an empty prompt, then types. No lock between check and keys. Some paths have no check (Continue, Bifrost pin, coordinator to build). Card Ask is refused, not held. | herdr |
| Wait for an agent | `wait` ends on a state change, a message, output text or a timeout check-in at 180 s. It is event driven. | `foreman wait` polls cards every 500 ms. `pi-wait` reads the scrollback for a marker line every 5 s. | herdr for builds. foreman for human answers. |
| Notes to a parent | Automatic, only when a child is blocked, in error or exited. Fixed text with the next command. No note while the parent already waits. | Close-out nags (30 min, then 3 h). Note to all coordinators skips busy panes. | herdr for timing and noise. foreman knows the ticket stage. |
| Resume | Automatic after restart, staggered 100 ms. Claude by session id from a SessionStart hook; Pi publishes its own resume command. | Manual Resume button. Claude `--resume`, Pi `--session-id`. Nothing comes back by itself. | herdr |
| Notifications | Delay 1 s and recheck. Silent for the pane in view. Two sounds. Click goes to the agent. Startup and resume never count as "finished". | New cards only. macOS notification has no click action. Browser notification opens Needs you. No sounds. Nothing for a session that finishes. | herdr |
| Keyboard | Command palette with key hints, go-to picker with one-key status filters, next and previous agent in on-screen order | None | herdr |
| CLI errors | An error kind, a message and a hint that names the next command. A stable exit code for each kind. "Nothing was typed" when a retry is safe. | Exit 0 for almost all outcomes. "Unavailable" covers a missing token, a slow reply and a real outage. | herdr |
| CLI docs | Help in the binary, `--skill` prints the agent manual, the command reference is generated, a test checks each doc example | No `--help`. Docs are a Markdown file and the skill. | herdr |
| Explain a status | `agent explain` shows the rule that matched and can replay a saved screen | None | herdr |
| Question and approval cards | None | Decision, batch, try-it review, chore, push, PR and merge cards, with standing answers and card questions | foreman |
| Tickets, stages, epics, PR stacks, previews, This week, Answers | None | All of them | foreman |
| Offline writes | None found | Spool to Postgres and replay; request ids make writes idempotent | foreman |
| Declared state machines | Not as a house rule | Every stateful feature | foreman |
| Several machines | Yes | No (a stated non-goal) | herdr. Not needed now. |
| Plugins, layouts, themes | Yes | No | herdr. Not needed. |

## Ideas to take, in order of value

Each item keeps tmux and the CLI. Size is the coordinator's estimate: S is one build, M is two or three, L needs a spec.

### A. Session status you can trust

1. **Read Claude's terminal title.** (S) Claude's title starts with a spinner glyph while it works and with `✳` when it is idle. tmux gives the title as `#{pane_title}`; our panes show it now. This replaces the 120 s quiet rule for Claude sessions, including those the board did not launch.
2. **Strict rules for "blocked", from a rules file.** (M) Mark a Claude pane as waiting only when a known prompt is at the live bottom of the screen (permission, question, MCP input). Keep the rules in a file with one rule per prompt, as herdr does. This gives a waiting signal for Claude sessions that have no hooks.
3. **Debounce working to idle.** (S, with 1) Three reads in a row before a session drops to idle. Waiting shows at once.
4. **Pi reports its own state.** (S to M) The `foreman-wait` Pi extension exists but Pi does not load it (ticket fm-3c3.5 is in progress). Finish it and load it. Send working, idle and blocked with a sequence number, and send only the latest state.
5. **`foreman session explain <name>`.** (S, after 2) Print the rule that matched and the screen text it matched. Accept a saved screen file, so a wrong status becomes a test.
6. **"Done, not yet seen".** (M) A build or coordinator that stops while you look elsewhere stays marked until its output was on screen in a front window. Add Mark unread. This is the missing state between Working and Idle for sessions with no report.

### B. Typing into panes safely

7. **One guarded send path.** (M) One function, one queue per pane, used by the board, by coordinators and by the skills. It refuses a blocked target unless forced, waits for an empty prompt (this is ticket fm-zgd.17.6), and reports whether the target started within 5 s. Replace the raw `tmux send-keys` in the dispatch skill with a `foreman send` command.
8. **Hold while a human types.** (S, in 7) tmux cannot see keystrokes, so use what we have: the prompt box is not empty. Hold up to 60 s, then give up with a clear result.
9. **Tag messages between agents.** (S) Wrap a coordinator note as `[foreman from <name>] … reply with: foreman send <name>`, so the receiver knows it is not from Ryan and knows how to answer.

### C. A CLI that tells the truth

10. **Error kinds, hints and exit codes.** (M) Each failure has a kind, a hint with the next command and its own exit code. Say "nothing was saved" only when that is true; otherwise "sent, result unknown: run foreman wait <id>". This is the same work as the reliability tickets (fm-nqk, fm-ua3.14, fm-ua3.16, fm-vg2, fm-ua3.8) and gives them one design.
11. **`foreman --help` and `foreman --skill` from the binary, with a doc test.** (M) The skill becomes a short stub that points to the binary, so the skill and the CLI cannot differ.
12. **A wait that ends on a state change.** (M, after 1 to 4) `foreman wait --session <build>` ends when the build becomes idle, blocked or gone. This replaces the marker reading in `pi-wait`. A check-in at a set time says "still working" and exits with its own code.

### D. Sessions page polish

13. **Priority sections.** (M) Pinned, Waiting on you, Done, Working, Idle; Idle folded and remembered; rows do not move on activity; time in the current state on each row; hover swaps the time for a pin.
14. **Peek.** (S to M) Open a session's live output as an overlay from any card or row, with a one-line header and "Open page". Make session names in output and on cards links.
15. **Children raise their parent.** (S) A coordinator row shows its most urgent build's state, and a folded coordinator opens when a build waits on you.
16. **Keys.** (M) `j` and `k` in on-screen order, a key to go to the next session that waits, and a command palette built from one command list with key hints.
17. **Snooze with early wake.** (M) Snooze a card or session for 1 hour, tonight or tomorrow; it returns early when its agent becomes blocked or done. Needs a reason to exist first: ask Ryan if cards stay in Needs you that he cannot act on yet.

### E. Notifications

18. **Notify on sessions, not only on cards.** (S to M) "<name> needs you" and "<name> finished", with a 1 s delay and a recheck, silent when that session is on screen, never on startup or resume. Click goes to the session. Two sounds, with an off switch.

### F. Recovery

19. **Automatic resume after a tmux or machine restart.** (M) We store the ids now. Offer one "Resume all (n)" action on the Sessions page after a restart, started 100 ms apart. Fully automatic resume is a later step.
20. **Save the last screen when a session exits.** (S) `foreman session capture` exists but no launcher calls it, so the dead view is often empty.

## Not worth taking

- Replacing tmux with herdr's runtime, and its plugins, layouts, themes and marketplace.
- Several machines in one list (a stated non-goal for foreman).
- The Board layout example. It is a static mock-up: no question text, no actions on cards. Our Needs you page does more.

## Suggested order

1. Group C item 10 with the open reliability bugs: one design, then the builds already proposed on the order card.
2. Group A items 1 to 4: cheap, and every later item depends on a status that is true.
3. Group B item 7: closes fm-zgd.17.6 and removes the unguarded sends.
4. Groups D and E: the visible polish, on top of a correct status.
5. Group F.
