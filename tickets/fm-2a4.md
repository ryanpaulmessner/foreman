---
id: fm-2a4
title: "Sessions attention: done-not-seen, pins, snooze and a finish notification"
type: epic
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-03
closed: null
close_reason: null
---

Spec: `docs/specs/sessions-polish.md` (approved by Ryan 2026-12-02, card cde71894). Design pack: `docs/specs/sessions-polish.design.md`. Model check: https://claude.ai/artifact/GktsSnB2uTh5SMBkexi4Na. Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, groups D and E).

## Goal

The board tells Ryan which sessions finished since he last looked, lets him keep chosen sessions on top, lets him put a card or a session away until a set time, and notifies him when a coordinator finishes.

## Why

The board knows "Waiting on you", "Working" and "Idle", but an idle session that just finished looks the same as one that has been idle all day. With about 20 live sessions Ryan cannot see which ones have new results, so he walks the terminals. The few sessions he drives himself are mixed in with the rest. Cards he cannot act on yet stay in Needs you and hide the ones he can act on; he chose "Snooze both" on card f4f3a3da. The only notifications are for new cards: nothing tells him that a coordinator finished its turn.

Success for Ryan: one look at the Sessions page shows what finished and is not yet seen; the mark goes away when he has looked, in the board or in the terminal; Needs you holds only what he can act on now.

## Non-goals

- Peek, keyboard keys and a go-to picker (spec `docs/specs/sessions-navigation.md`).
- A new "priority" view of the Sessions page. The tree and the grid stay; they get the new marks.
- Sounds.
- A snooze that stops the agent. A snoozed card's agent keeps waiting, as today.
- Snooze times other than the three presets, and repeat snoozes by rule.
- Seen state per browser or per device: one board, one Ryan.
- Anti-goal: a "Done" mark or a finish notification for a session Ryan was looking at when it finished, or for a session that only started or resumed.

## Acceptance checks

- [ ] A coordinator that ends a turn while its pane is not on screen shows "Done" on the Sessions page within 10 s and is counted in "Done <m>". Baseline: "Idle".
- [ ] The same turn ending while Ryan has that pane in front in a focused terminal: no "Done", no notification.
- [ ] Switching to the pane of a "Done" session in the terminal clears the mark within two ticks; so does 2 s on its Recent output tab in a focused browser tab. A browser tab in the background does not clear it.
- [ ] A session that was resumed and becomes idle for the first time is not "Done". A session launched with a task that finishes that task is "Done".
- [ ] A build that shows "In review" is counted as in review, not in "Done <m>".
- [ ] A snoozed card still shows as pending, with "snoozed until <time>", on its ticket page, and the waiting-without-card check does not flag its ticket.
- [ ] A card that wakes sends one "Back from snooze" notification on each channel, and a reload sends none again.
- [ ] A session that finished while snoozed is "Done" when it wakes and sends its finish notification then.
- [ ] The Pinned group, the Snoozed group and the row actions work in the Grid view.
- [ ] "Mark as not seen" puts "Done" back; "Mark as seen" clears it.
- [ ] A pinned session shows in "Pinned" and in the tree; a reload keeps the pin.
- [ ] A folded coordinator whose build waits on Ryan opens by itself and showed "1 waiting" before.
- [ ] Snooze a card for 1 hour: it leaves the list, the nav number drops by one, the page title too, and no notification is sent for it. After the time (fake clock) it is back and counts again.
- [ ] A snoozed card whose agent sends a card reply wakes at once.
- [ ] A snoozed session that starts to wait on Ryan wakes at once and its card notifies as today.
- [ ] A session that waits on Ryan has no session Snooze action.
- [ ] A board restart keeps the snoozes, and one whose time passed during the restart is awake after it.
- [ ] A coordinator that becomes "Done" sends one finish notification; a build with a live coordinator sends none; a snoozed session sends none; `board.finish_notifications = false` sends none.
- [ ] The model check of the done and snooze rules holds (report: https://claude.ai/artifact/GktsSnB2uTh5SMBkexi4Na).
- [ ] From outside the code: for half a day of normal work, Ryan notes each wrong "Done" mark. The target is no more than one wrong mark in ten.

## Ask-first boundaries

- Any change to what the asking agent sees when its card is snoozed.
- A notification for every build, or a sound.
- Changing the tree's order, or adding a third view beside Tree and Grid.
- Storing seen state or pins outside the board's database.
- Starting the "Done" tickets before the session status monitor ticket (fm-w7e.2) is done.
