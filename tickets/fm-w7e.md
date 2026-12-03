---
id: fm-w7e
title: "Session status you can trust: terminal title, prompt rules and agent reports"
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

Spec: `docs/specs/session-status.md` (approved by Ryan 2026-12-02, card bc28af91). Design pack: `docs/specs/session-status.design.md`. Model check: https://claude.ai/artifact/YGXbyYqjSqYczp759U9VJQ. Mockup: https://claude.ai/artifact/2zKujHQoZCm5LhRVi4BKXK. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, group A).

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

## Acceptance checks

- [ ] A Claude session that ends a turn shows Idle on the Sessions page within 10 s. Baseline: 120 s.
- [ ] A Claude session that starts a turn shows Working within 5 s.
- [ ] A Claude session that was started by hand in tmux and registered (no hooks) shows "Waiting on you" within 5 s of a Bash permission dialog, and leaves that state within 10 s after the dialog is answered in the terminal (two reads in a row must show no dialog; measured 6.2 s on 2026-12-03). Baseline: never waits.
- [ ] The same dialog text in the scrollback of an idle session does not make it wait (saved-screen test).
- [ ] A session whose only output is a spinner or a clock is not held in Working by that output when its title says idle.
- [ ] A Pi build started by `pi-window` that shows a confirm prompt shows "Waiting on you" within 5 s with no `pi-wait` running. Baseline: working or idle.
- [ ] A Pi build that ends a turn with no question shows Idle within 10 s.
- [ ] A program that is neither Claude nor Pi behaves as today (activity rule, 120 s).
- [ ] `foreman session explain <name>` names the signal and, for a rule, prints the lines it matched. `--file` gives the same answer for a saved copy of that screen.
- [ ] For 10 working sessions over 5 minutes with no status change, the monitor makes no session row update. Baseline: one update per session per tick with output.
- [ ] From outside the code: for one hour of normal work, compare the board's status of 5 sessions with a human look at the panes at 12 random times; all 60 agree, or each difference has a named cause.

## Ask-first boundaries

- Any new state or transition in the session lifecycle machine.
- A monitor tick faster than 3 s, or a screen capture of every pane on every tick.
- A change to Ryan's Pi settings file or to Claude's settings.
- Making a card for a program that is not Claude Code or Pi.
- Removing the activity rule.
