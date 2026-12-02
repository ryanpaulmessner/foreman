---
id: fm-eww
title: "Recovery after a restart: resume sessions with one button and keep the last screen"
type: epic
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-02
closed: null
close_reason: null
---

Spec: `docs/specs/session-recovery.md` (approved by Ryan 2026-12-02, card f33afd5d). Design pack: `docs/specs/session-recovery.design.md`. Model check: https://claude.ai/artifact/H3c9qzaFxcpJbfm3EbqC7B. Mockup: https://claude.ai/artifact/SVqX4JNiE5c3TcMdGpNYV8. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, group F).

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

## Ask-first boundaries

- Any resume with no click.
- Killing or restarting a tmux server that holds Ryan's live sessions, for a test or for any reason.
- A screen save more often than one time per 60 s per session, or a save of more than 200 lines.
- A change to what a single Resume does (command line, first prompt, where the pane opens). The batch may use the existing model-resume path for Pi builds; it may not change it.
- A change to Ryan's Pi or Claude settings.
