# Recovery after a restart

Status: approved by Ryan on 2026-12-02 (card f33afd5d). Draft epic: `draft:session-recovery` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, group F. Spec 5 of 5 from the herdr comparison.

## Goal

After tmux or the machine restarts, the Sessions page shows which sessions ended in that restart and starts the chosen ones again with one button, and an ended session's page shows its last screen.

## Why

Today a tmux or machine restart ends every session row on the board. Nothing says that they ended together or why, and Ryan presses Resume on each session, one at a time. The board has what it needs to resume most of them (the Claude conversation id, or the Pi session id with its worktree). The ended view is often empty ("No output was saved for this session."), because a screen is saved only when Ryan stops or parks a session, or had its page open.

Ryan chose "One button" on card eeca8f4b: nothing starts by itself, because each resumed agent uses tokens and a Pi build on Opus bills as API usage.

Success for Ryan: after a restart he opens Sessions, sees the list, unchecks what he does not want, presses one button, and his coordinators and builds are back in a few minutes. For each ended session he can read what was on its screen.

## Non-goals

- Resuming sessions with no click.
- Restoring the tmux layout (which window, which split, pane sizes). A resumed session opens where a single Resume opens it today.
- Resuming panes the board does not know.
- Starting the board itself after a reboot (launchd does that).
- Saving the full scrollback. The saved screen is the last 200 lines, as today.
- Anti-goal: a session that is started two times, or a build that starts on a paid model without Ryan seeing the model before he presses the button.

## Decisions

1. **Why a session ended is stored (agent call).** The session row gets an end reason: stopped by Ryan, parked, exited by itself, pane gone, or restart. It also keeps the state the session was in just before it ended (working, waiting, idle), which the end step overwrites today. Today only "ended" is stored and the page guesses the reason from the saved screen's source.

2. **What counts as a restart (agent call).** In one monitor pass over both tmux sockets, the reason is "restart" when one of these is true for a socket:
   - It is a new server: its start time is later than the one the board last saw for that socket. Then every live session on that socket ends with reason restart, also one whose old pane id is listed again, because a new server numbers its panes from zero and that pane belongs to something else.
   - The server does not exist and two or more live sessions end in that pass. One session that ends with "no server" is "pane gone": tmux exits when its last window closes, so that is Ryan closing his last pane, not a restart.

   All sessions that end this way in one pass form one restart batch. A single pane that goes away while its server lives is "pane gone". A tmux error is not a restart: nothing ends. The cases the code reads as an empty listing today stay as they are.

3. **The restart banner (user: "One button", card eeca8f4b; the details are agent calls).** While a batch is open, the Sessions page shows a banner above the tree: "<n> sessions ended when tmux restarted, <time> ago." with the list and one button, "Resume <k> sessions".
   - One row per session: a checkbox, the name, the kind, the agent and model, the ticket, and what it was doing when it ended (Working, Waiting on you, Idle).
   - A session that can resume is checked. A session that cannot resume is listed without a checkbox, with the reason the board has today ("no conversation id", "the worktree is gone", "the Pi session file is gone").
   - Sessions that were idle for more than 24 h before the restart are not checked. (agent call: a coordinator left open for days is not what Ryan wants back first.)
   - A Pi build whose stored model bills as API usage (today: Opus in Pi) is not checked, and its row says "not checked: paid model". Ryan can check it. (agent call, from his standing rule on Pi billing)
   - The reasons for "cannot resume" are the board's existing texts for the single Resume button.
   - "Dismiss" closes the banner. The sessions stay in "Show ended" and keep their own Resume button.
   - A batch that is not used closes by itself after 24 h.

4. **Resume order and pace (agent call).** Pressing the button resumes the checked sessions one at a time: the main coordinator, then the other coordinators, then builds. A build starts after its coordinator, so it opens where a single Resume opens it today (a Pi build in its live coordinator's window; all others in their own window). The next session starts when the one before it has left the "starting" state, has failed, or 60 s have passed, and not less than 2 s after it. Each session uses the same resume code as the single Resume button, with the same first prompt.

   One difference from the single Resume, for Pi builds: the batch resumes a Pi build on its stored model and pins it, through the existing "Resume on <model>" path. A plain Resume of a Pi build does not pass the model, so the build could start on another model than the banner shows.

5. **Results (agent call).** The banner shows progress row by row: "Waiting", "Starting…", "Resumed", "Not resumed: <reason>", "Started, not confirmed" (60 s passed in "starting"), "Skipped: already running" (Ryan resumed it by hand in the meantime). When all rows are done the banner shows "<k> resumed, <m> not resumed." and Dismiss. A failure does not stop the rows after it, with one exception: when a coordinator fails, its builds still resume and open in their own window, as a single Resume does when the coordinator is dead.

6. **State table for a restart batch (agent call).**

   | State | Event | Next |
   |---|---|---|
   | (none) | a tick finds a restart with one or more live sessions | offered |
   | offered | Ryan presses Resume | resuming |
   | offered | Ryan presses Dismiss | dismissed |
   | offered | 24 h pass | expired |
   | offered | a second restart ends more sessions | offered (the new sessions join the open batch) |
   | resuming or done | a second restart ends sessions | interrupted; a new batch is offered with the sessions that ended |
   | resuming | a row finishes (resumed, not resumed, skipped) and rows are left | resuming |
   | resuming | the last row finishes | done |
   | resuming | the board restarts | resuming (it continues with the rows that are left) |
   | done | Ryan presses Dismiss, or 24 h pass | dismissed |

   Rules, in Ryan's words:
   - Nothing starts before I press the button.
   - A session I unchecked never starts from the banner.
   - A session starts at most one time from one batch.
   - A session that is already running is skipped.
   - A coordinator starts before its builds.
   - A board restart in the middle does not start a session a second time and does not lose the rows that are left.
   - At most one batch is open.

7. **The last screen is saved when an agent exits (agent call).** The three launch command lines (the board's session launch, the board's coordinator wrapper, and the `pi-window` build launcher in the skills repo) call `foreman session capture` right after the agent command ends. The command exists today and nothing calls it. For a session on the default tmux server, that call also ends the session row with the reason "exited"; today such a row stays live on the "press enter" line until its pane closes, so a restart would list an agent that had already exited.

8. **The last screen is saved while a session runs (agent call).** A restart kills the pane, so no exit step runs. The monitor saves the last 200 lines of each live session at most one time per 60 s, and only when the session's output changed since the last save. Today this "poll" save happens only while the session's page is open. A poll save never replaces a save from exit, stop or park, as today.

9. **Ended view copy (agent call).** The session page's ended header uses the stored reason:

   | Reason | Copy |
   |---|---|
   | Restart | "Ended <time> ago, when tmux restarted." |
   | Stopped | "Ended <time> ago. You pressed Stop." (today's words) |
   | Parked | as today |
   | Exited | "Ended <time> ago. The agent exited." |
   | Pane gone | "Ended <time> ago. The pane closed." |

   Under the saved screen: "Screen from <time> ago" and its source ("saved when the agent exited", "saved <n> s before the session ended").

## UI states (Sessions page, restart banner)

Mockup: https://claude.ai/artifact/SVqX4JNiE5c3TcMdGpNYV8

| State | Copy |
|---|---|
| No open batch | No banner. |
| Offered | "<n> sessions ended when tmux restarted, <time> ago." · list · [Resume <k> sessions] [Dismiss] |
| Offered, nothing can resume | "<n> sessions ended when tmux restarted, <time> ago. None of them can resume." · list with reasons · [Dismiss] |
| Offered, nothing checked | The button is off: "Resume 0 sessions". |
| Resuming | Per row: "Waiting", "Starting…", "Resumed", "Not resumed: <reason>", "Skipped: already running". The button is replaced by "Resuming <i> of <k>…". |
| Done | "<k> resumed, <m> not resumed." · [Dismiss] |
| tmux cannot be read | The existing line "Cannot read tmux. States can be out of date." No batch is made. |

## Acceptance checks

- [ ] Kill the tmux server of a scratch board with 4 registered sessions (one coordinator, two builds, one session with no conversation id): within two ticks the Sessions page shows the banner with 4 rows, 3 checked, 1 with its reason. Baseline: four ended rows, no banner.
- [ ] Nothing starts before the button is pressed (wait 2 minutes, count tmux panes).
- [ ] Resume with one build unchecked: the coordinator starts first, then the checked Pi build in the coordinator's window; the unchecked build does not start.
- [ ] A Pi build resumed from the banner runs on its stored model and Pi shows that model as pinned.
- [ ] A Pi build on a paid model is not checked and says why.
- [ ] After a restart, a stale row whose pane id exists again on the new server is ended with reason restart, not kept live.
- [ ] One session that ends because the tmux server exited with its last window gets "pane gone" and no banner.
- [ ] A second restart during a resume closes the open batch as interrupted and offers a new one; no session has two panes.
- [ ] An agent that had exited before the restart is not in the banner.
- [ ] A session resumed by hand before the button is pressed is "Skipped: already running".
- [ ] Restart the board in the middle of a resume: the rows that are left resume, and no session has two panes.
- [ ] A single pane that is closed by hand while the server lives gets the reason "pane gone" and makes no banner.
- [ ] A tmux error (not "no server") ends nothing and makes no banner.
- [ ] After a restart, the ended page of a session that was working shows a screen that is at most 60 s older than the restart. Baseline: "No output was saved for this session."
- [ ] An agent that exits by itself in a board-launched session and in a `pi-window` build leaves a screen saved "when the agent exited".
- [ ] 10 idle sessions for 10 minutes cause no screen save (output did not change).
- [ ] The model check of the batch table holds its rules (report: https://claude.ai/artifact/H3c9qzaFxcpJbfm3EbqC7B).
- [ ] From outside the code: on Ryan's machine, after a real `tmux kill-server` on the board's test socket with real Claude and Pi sessions, the banner resumes them and each agent continues its conversation.

## Verification plan

- Seam 1 (existing): the monitor with a fake tmux runner: "no server", a new server start time, one pane gone, a tmux error.
- Seam 2 (new, small): the restart batch machine, one test per row of the state table.
- Seam 3 (existing): the resume code with a fake launcher, for order, pace and the skip rule.
- Seam 4 (existing): LiveView tests for each banner state and the ended-view copy.
- Seam 5 (existing): the capture store, for the 60 s rule and the precedence of sources.
- Outside check: the real kill-server run, on a separate tmux socket so Ryan's live sessions are not touched.
- UI evidence: `verify ui` of the Sessions page banner and the ended page at 1440 and 820, light and dark, before and after.

## Ask-first boundaries

- Any resume with no click.
- Killing or restarting a tmux server that holds Ryan's live sessions, for a test or for any reason.
- A screen save more often than one time per 60 s per session, or a save of more than 200 lines.
- A change to what a single Resume does (command line, first prompt, where the pane opens). The batch may use the existing model-resume path for Pi builds; it may not change it.
- A change to Ryan's Pi or Claude settings.

## Left to the builder

- How the board learns a tmux server's start time.
- How the list of paid models is known (the board's `model_fallbacks` config or a new list).
- The table and column names for the batch and its rows.
- The banner's exact layout inside the Sessions page, following the mockup.
