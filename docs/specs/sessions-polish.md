# Sessions attention: done-not-seen, pins, snooze and a finish notification

Status: approved by Ryan on 2026-12-02 (card cde71894). Draft epic: `draft:sessions-polish` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, groups D and E. Spec 4a of the herdr comparison. Peek, keys and a command palette are spec 4b, written after this one.

## Goal

The board tells Ryan which sessions finished since he last looked, lets him keep chosen sessions on top, lets him put a card or a session away until a set time, and notifies him when a coordinator finishes.

## Why

The board knows "Waiting on you", "Working" and "Idle", but an idle session that just finished looks the same as one that has been idle all day. With about 20 live sessions Ryan cannot see which ones have new results, so he walks the terminals. The few sessions he drives himself are mixed in with the rest. Cards he cannot act on yet (he waits for Arnoldo, or for a deploy) stay in Needs you and hide the ones he can act on; he chose "Snooze both" on card f4f3a3da. The only notifications are for new cards: nothing tells him that a coordinator finished its turn.

Success for Ryan: one look at the Sessions page shows what finished and is not yet seen; the mark goes away when he has looked, in the board or in the terminal; Needs you holds only what he can act on now.

## Non-goals

- Peek, keyboard keys and a command palette (spec 4b).
- A new "priority" view of the Sessions page. The tree and the grid stay; they get the new marks.
- Sounds.
- A snooze that stops the agent. A snoozed card's agent keeps waiting, as today.
- Snooze times other than the three presets, and repeat snoozes by rule.
- Seen state per browser or per device: one board, one Ryan.
- Anti-goal: a "Done" mark or a finish notification for a session Ryan was looking at when it finished, or for a session that only started or resumed.

## Decisions

1. **"Done" is idle and not yet seen (agent call).** The board stores two times per session: when it last finished (it went from working to idle) and when Ryan last saw it (decision 2). A session is "done" while it is idle and its finish time is later than its seen time. It stops being done when it is seen, starts to work again, or ends.
   - A finish that happens while Ryan looks at the session sets both times, so it is not done.
   - The first idle after a resume is not a finish: a resume only loads the old conversation. The first idle after a launch with a task is a finish.
   - A session that goes from waiting on a question to idle with no work in between has not finished again; it keeps the finish time it had.
   - Which label shows: Waiting on you, then In review (a build with a report, as today), then Done, then Working, then Idle. This is which label wins, not a sort order; the tree's order does not change, and the grid sorts Done after Waiting.
   - Counts ("Done <m>", a folded coordinator's "2 done") count the label that shows, so a build In review counts as in review.
   - "Mark as not seen" on an idle session that never finished sets its finish time to the time it became idle.

   The status itself comes from spec 2 (session status), and this spec is built after it.

2. **What "seen" means (agent call).** A session is seen when one of these is true:
   - Board: its detail page is open with the Recent output tab shown, in a browser tab that is visible and has focus, for 2 s. Today the page reports only "visible" to the board; it also reports focus.
   - Terminal: its pane is the active pane of the active window of a tmux client that has focus, on two monitor ticks in a row. The monitor reads the clients of both tmux servers for this; today it reads no client focus. tmux reports client focus (focus events are on in Ryan's tmux). If tmux gives no focus fact for a client, the client's last activity within 10 s is used.
   - Ryan presses "Mark as seen" on the row.

   Seen is stored on the board as a time. "Mark as not seen" on a row puts "Done" back.

3. **Where "Done" shows (agent call).** On the tree row, the grid card and the session page badge: a "Done" badge with the line "finished <time> ago". The strip above the tree becomes two groups: "Waiting on you <n>" and "Done <m>". A folded coordinator row shows counts of its builds that wait or are done ("1 waiting · 2 done"), and it opens by itself when one of its builds starts to wait on Ryan; this one event overrides the fold that the browser remembers. The Done badge, the Pinned group, the Snoozed group and the row actions apply in the Tree view and in the Grid view.

4. **Pins (agent call).** A pin button shows on a session row on hover and focus. Pinned sessions show in a "Pinned" group above the strip, in the order they were pinned, with their normal badge; they also stay in the tree. A pin lasts until Ryan removes it or the session has been ended for 7 days. A pinned session that has ended stays in the Pinned group; it shows in the tree only when "Show ended" is on.

5. **Snooze for cards (user: "Snooze both", card f4f3a3da; the details are agent calls).** A pending card in Needs you has a Snooze action with three choices: "1 hour", "Tonight" (19:00) and "Tomorrow" (09:00), in the board's time zone. A choice whose time is less than 15 minutes away is not offered.
   - A snoozed card leaves the list and goes to a folded "Snoozed <n>" group at the end of Needs you, with "until <time>" and a Wake button.
   - A snoozed card is left out of: the Needs you list, the inbox number (the nav and the page title), the request drawer, the notifications, and the "Waiting on you" strip on Sessions.
   - On all other pages that show pending cards (ticket, epic, initiative, This week) it stays a pending card, with "snoozed until <time>". The board's checks for work that waits without a card still count it as a card.
   - When it wakes, at its time or early, the board sends one notification "Back from snooze: <question>" on both channels.
   - It wakes at its time, when Ryan presses Wake, or early when the card changes: the agent replies on the card or updates it.
   - The agent that asked keeps waiting. Its session shows "Waiting on you · snoozed until <time>" and is not in the "Waiting on you" strip.
   - All card kinds can be snoozed. A card that closes for any reason ends its snooze.

6. **Snooze for sessions (user: "Snooze both"; the details are agent calls).** A session row that is Working, Done or Idle has the same Snooze action. A snoozed session moves to a folded "Snoozed <n>" group under the tree, shows no "Done" mark and sends no finish notification. It wakes at its time, when Ryan presses Wake, or early when it starts to wait on Ryan. A session that finished while it was snoozed is "Done" when it wakes, and its finish notification is sent then. A session that waits on Ryan cannot be snoozed; he snoozes its card.

7. **Snooze state table (agent call).**

   | State | Event | Next |
   |---|---|---|
   | (none) | Ryan picks a time | snoozed |
   | snoozed | the time comes | woke (time) |
   | snoozed | Ryan presses Wake | woke (by hand) |
   | snoozed | card: the agent replies or updates it; session: it starts to wait on Ryan | woke (early) |
   | snoozed | the card closes or the session ends | ended |
   | snoozed | Ryan picks another time | snoozed (new time) |

   Rules, in Ryan's words:
   - A snoozed item is never counted and never notifies.
   - A snoozed item always comes back: at its time, or early when it needs me.
   - A session that waits on me is never hidden by a session snooze.
   - Waking an item shows it where it was, with its real state at that moment.
   - A board restart keeps every snooze and wakes the ones whose time passed while it was down.

8. **Finish notification (agent call).** When a session becomes "Done" and is still "Done" 5 s later, the board sends one notification: title "<session> finished", body "<project> · <ticket or kind>". It is sent for coordinators, and for a build only when its coordinator is not live (a live coordinator handles its builds). It goes out on the same two channels as card notifications, through a new session path beside the card path: the macOS notification (no click action, as today) and the browser notification, where a click opens the session page. One notification per finish: the key is the session and its finish time, so a reload or a board restart sends none again. `board.finish_notifications = false` turns it off; the key is added to the board's config schema. Card notifications do not change, apart from the "Back from snooze" one in decision 5.

## UI states

Mockup: https://claude.ai/artifact/N71ZHN8PEUeQGbw57ToqAb

**Sessions page**

| Part | State | Copy |
|---|---|---|
| Row badge | Done | "Done" · "finished <time> ago" |
| Row badge | Waiting, card snoozed | "Waiting on you" (soft) · "snoozed until <time>" |
| Strip | Waiting and done | "Waiting on you <n>" · "Done <m>" |
| Strip | Nothing waits, nothing done | No strip, as today |
| Pinned group | One or more pins | "Pinned" · the pinned rows |
| Pinned group | No pins | Not shown |
| Folded coordinator | Builds wait or are done | "<n> waiting · <m> done" beside its name |
| Snoozed group | One or more | "Snoozed <n>" (folded) · each row: name, "until <time>", [Wake] |
| Snoozed group | None | Not shown |
| Row actions (hover, focus, and a menu button for touch) | | Pin / Unpin · Snooze: 1 hour, Tonight, Tomorrow · Mark as seen / Mark as not seen |
| Snooze failed (error) | | "Not snoozed. Try again." in the board's error line |

**Needs you**

| Part | State | Copy |
|---|---|---|
| Open card | Snooze action | "Snooze" · 1 hour · Tonight · Tomorrow |
| After snooze (success) | | Result line, 10 s: "Snoozed until <time>." with Undo (new on this page; it wakes the card) |
| Snoozed group | One or more | "Snoozed <n>" (folded) · each row: card title, "until <time>", [Wake] |
| Empty list, some snoozed | | "Nothing needs you now. <n> snoozed." |
| Empty list, none snoozed | | Today's empty text |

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
- [ ] From outside the code: for half a day of normal work, Ryan notes each time the board shows "Done" for a session he had already seen, or misses one he had not seen. The target is no more than one wrong mark in ten.

## Verification plan

- Seam 1 (new, pure): the seen decision. Input: the session's pane, the tmux clients (active pane, focus, last activity), the board page signal. Output: seen or not. Tested without tmux.
- Seam 2 (existing): the monitor with a fake tmux runner, for "Done" on quiet, the first-idle rule and the two-tick rule.
- Seam 3 (new, small): the snooze machine, one test per row of the table, with a fake clock.
- Seam 4 (existing): the pending-cards query and the inbox count, with snoozed cards.
- Seam 5 (existing): LiveView tests for each UI state above; the two notification paths with a fake sender.
- Outside check: the half-day note above, in the evidence folder.
- UI evidence: `verify ui` of the Sessions page and Needs you at 1440 and 820, light and dark, before and after.

## Ask-first boundaries

- Any change to what the asking agent sees when its card is snoozed.
- A notification for every build, or a sound.
- Changing the tree's order, or adding a third view beside Tree and Grid.
- Storing seen state or pins outside the board's database.
- Starting this work before the session status spec's monitor ticket (fm-w7e.2) is done.

## Left to the builder

- Table and column names for seen time, pins and snoozes.
- How the browser tells the board that the output tab is visible and focused (the page already reports visibility for the output reader).
- The exact place of the row actions, following the mockup.
- How "Tonight" and "Tomorrow" read the board's time zone setting.
