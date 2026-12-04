# One safe way to type into a pane

Status: approved by Ryan on 2026-12-02 (card fdc91b66). Draft epic: `draft:safe-send` (project `foreman`). Source: `notes/2026-12-02-research-herdr-comparison.md`, group B. Spec 3 of 5 from the herdr comparison.

## Goal

Every text that the board or an agent types into a session's pane goes through one guarded sender that waits for an empty prompt, never types into a dialog, never types the same text twice, and reports what happened.

## Why

Today seven code paths type into panes, each with its own rules. Card answers and relaunch notes are held and retried. Card Ask and Send message are refused when the agent works, and the text is lost (Ryan, 2026-11-04: "The question was not sent"). A note to all coordinators skips the busy ones. Continue and the model-pin lines are typed with no check. Coordinators message their builds with raw `tmux send-keys`, with no check at all. Between the board's check and its keystrokes nothing stops Ryan's own typing from mixing with the board's text.

Success for Ryan: he can press Ask or Send at any time and the text arrives when the agent can read it; a text never lands inside a prompt he is typing or answers a dialog; and each sender learns if the agent got the text.

## Non-goals

- Typing into a pane from the browser key by key (an in-browser terminal).
- A "force" option that types into a dialog or over a draft.
- Answering permission dialogs from the board. The existing answer paths for board-launched sessions (digit keys for a question with options, the Reply box) keep their own checks and are not moved.
- Reading what a human types as it happens. tmux does not give the board keystrokes; the board reads the prompt box.
- Messages between machines.
- Anti-goal: a retry that types a text a second time because the first result was not clear.

## Decisions

1. **One message queue (agent call).** Data: the queue table gets the sender and the hold time, new kinds and states, and its unique index on the card id becomes a plain index (design pack, Data). The board keeps one queue of pane messages. Each message has a target session, a sender, a kind, the text, and a state. These go through it: an answer that goes to a coordinator as a note and a relaunch note (both in the queue today), a card question (Ask on a card), Send message on the session page, a note to all coordinators and registered sessions, and the new `foreman send` command. The queue is the existing queued-notes store, extended so the target can be any live session (today: a coordinator only), the new kinds are allowed, and one card can have more than one message over time (today a unique index allows one note per card for all time).

   One typing function serves the queue and every other path that types (decision 9). It holds one lock per pane, so two texts are never typed into one pane at the same time, and it does the check before Enter (decision 3).

2. **When a message is typed (agent call).** The sender types a message only when all of these hold:
   - the session is idle or waits on a question in chat (not working, not waiting on a permission dialog or a usage limit; Continue is the one message allowed at a usage limit);
   - the screen check for that agent says the prompt box is empty, read at that moment;
   - no other message is being typed into that pane.

   Session status comes from spec 2 (session status), and this spec is built after it. Today's status cannot do this job: a Pi build with an empty editor passes the screen check while it works, and the board's own typed text counts as "output", so every message would look started.

3. **Check again before Enter (agent call).** After the text is typed and before Enter, the sender reads the prompt box again. Today the screen checks say only "empty" or "not empty"; they get a reader that returns the text in the box for Claude and for Pi. The sender presses Enter only when the box text equals the typed text, where both are compared with rows joined and each run of spaces and line breaks counted as one space. If the box holds other text (Ryan typed at the same time), or the box cannot be read back, the sender does not press Enter, changes nothing more, and ends the message as "not entered". The board never tries to delete text in a pane.

4. **How long a message is held (the note-to-all rule: user, "Wait 10 min", card b49fe4e7, 2026-12-02; the rest: agent call).**

   | Kind | Held until | If it cannot be sent |
   |---|---|---|
   | Card question (Ask) | Sent, cancelled, or the session ends | Ended: today's ended-session copy with the text in the copy field |
   | Send message (session page) | Sent, cancelled, or the session ends | Same |
   | Answer or relaunch note to a coordinator | Sent. As today it waits while the coordinator is ended and is typed when the coordinator resumes. | As today |
   | Note to all coordinators | 10 min for each busy coordinator. Today a busy coordinator is skipped at once. | Listed as "Not sent: still busy after 10 min" |
   | `foreman send` | `--timeout` (default 60 s) | The command ends with "nothing was typed" |

5. **What the sender learns (agent call).** Each message ends in one state:

   | State | Meaning | Typed? |
   |---|---|---|
   | sent, started | The text and Enter went in and the session went to working within 10 s | Yes |
   | sent, not started | The text and Enter went in and the session did not start | Yes |
   | not entered | The box did not hold exactly the typed text before Enter (other typing, or it could not be read back); no Enter | Text only |
   | expired | The hold time ended | No |
   | cancelled | Ryan or the sender cancelled it | No |
   | session ended | The session ended before it could be typed | No |
   | failed while typing | tmux failed after the first keystroke | Unknown; never retried |

   Only "expired", "cancelled" and "session ended" mean nothing was typed, and only those may be sent again by the sender.

6. **State table (agent call).**

   | State | Event | Next |
   |---|---|---|
   | waiting | prompt is empty and the session can take it | typing |
   | waiting | hold time ended | expired |
   | waiting | cancel | cancelled |
   | waiting | session ended | session ended |
   | typing | the prompt is not empty at the last check, before any key | waiting |
   | typing | box holds exactly the text | entered |
   | typing | box holds other text, or cannot be read back | not entered |
   | typing | tmux error, or no result for 60 s (a board restart in the middle) | failed while typing |
   | waiting | the card of a card question is answered or closed | cancelled |
   | entered | session went to working within 10 s | sent, started |
   | entered | 10 s passed, or the board restarted after Enter | sent, not started |

   "Session ended" is an end state for a card question, Send message, a note to all and `foreman send`. An answer note and a relaunch note keep today's rule and wait for their coordinator to resume.

   Rules, in Ryan's words:
   - A text is typed at most one time.
   - No key is typed without a check, just before it, that the prompt box is empty and the agent is idle.
   - Enter is pressed only when the box holds exactly the text the board typed, and the agent is idle.
   - When other typing is in the box, no Enter is pressed.
   - Two messages are never typed into one pane at the same time.
   - A message that was not typed can always be cancelled.
   - A board restart does not lose a waiting message and does not type one twice.

   Known limit, found by the model check: each check and the key that follows it are milliseconds apart, and tmux gives no way to make them one step. If Ryan sends his own text in that moment, the board's text can land in the box while the agent works. The board then presses no Enter and the message ends "not entered". The first draft of this spec promised "nothing is typed while the agent works or a dialog shows"; that promise cannot be kept, so it is not a rule.

7. **`foreman send` (agent call).** `foreman send <session> "<text>" [--timeout <s>] [--wait]` puts a message in the queue for a live session by its registered name and waits for its end state. The text is one line; with its tag it is 1 to 2000 bytes, as today (a card question's own limit stays 1900). The board finds the sender by its registered session name, as it does for an ask. `--wait` also waits until the target next becomes idle or waiting, and prints that state. A coordinator may send to its builds and to other coordinators; a build may send to its own coordinator. The result uses the result kinds and exit codes of spec 1, with the states of decision 5 in the output: exit 0 for "sent, started"; one code each for "sent, not started", "not entered", "expired" and "session ended". The `dispatch` skill uses it in place of raw `tmux send-keys`, and `pi-wait` stays for the done marker.

8. **Who sent it (agent call).** A typed message starts with a tag the agent can tell from Ryan's own words: `[foreman note from <sender>]` (today's form, kept) and, for a message from another session, `[foreman from <sender>; reply with: foreman send <sender> "<text>"]`. Card questions keep `[card question <id>]`. The foreman skill tells agents that a tagged message is not an instruction from Ryan.

9. **Paths that type but are not in the queue (agent call).** Continue (the session-page control and the two card paths), the model-pin lines of a model resume, the close-out nag, the Reply box and the digit keys for a question with options keep their own checks and their own retry rules. They change in two ways only: they use the one typing function, so they take the per-pane lock, and those that type a line of text get the check before Enter. Today none of them reads the prompt box before Enter. The dispatch skill's raw `tmux send-keys` for messages to builds is replaced by `foreman send`; the launcher's own model-pin keystrokes at build start stay.

10. **Replaces (agent call).** Ticket fm-zgd.17.6 (Ask holds the question). Its card copy, decided by Ryan on card e144ba3b, is kept.

## UI states

Mockup: https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe

**Card on Needs you, Ask about this**

| State | Copy |
|---|---|
| Waiting to send | Info line: "Waiting to send: <session> is working." with Cancel. Cancel puts the text back in the box. |
| Sent | The question shows in the card thread, as today. |
| Sent, not started | Thread entry plus: "Sent. <session> did not start to work on it." with Focus terminal. |
| Not entered | "Not sent: <session>'s prompt had other text. The question is in its prompt box without Enter." with Focus terminal. |
| Cancelled by the card | Thread entry: "Not sent: the card was answered first." |
| Session ended | Today's ended-session copy with the text in the copy field. |

**Session detail page, Send message**

| State | Copy |
|---|---|
| Empty | The box and Send, as today. Send is on for every live session (today: only idle or waiting on a question). |
| Waiting to send | Under the box: "Waiting to send: <session> is working." with Cancel. One waiting message at a time; the box is off until it is sent or cancelled. |
| Sent | "Sent <time> ago." for 10 s, then the empty state. |
| Sent, not started / Not entered / Session ended | The same copy as on the card, with "message" in place of "question" (changed on 2026-12-04, found in the review of fm-jsa.5: "question" read wrong on this page). |

**Sessions page, Note to all coordinators**

After Send, a result list with one row per coordinator: "Sent", "Waiting to send (working)", "Not sent: ended", and after the hold time "Not sent: still busy after 10 min".

## Acceptance checks

- [ ] Ask on a card from a working session: the card shows the waiting line; the question is typed one time when the session becomes idle with an empty prompt; it shows in the thread. Baseline: red "The question was not sent" and the text is lost.
- [ ] Cancel before it is sent puts the text back in the box and nothing is typed.
- [ ] A reload and a board restart keep a waiting message; after the restart it is typed one time.
- [ ] A draft in the session's prompt box holds the message; it is typed after the box is empty.
- [ ] Text that appears in the box between the board's typing and its Enter: no Enter is pressed and the state is "not entered" (test with a fake tmux that changes the box).
- [ ] A session that shows a permission dialog at the check gets no keystrokes from any message kind.
- [ ] Two messages for one pane are typed one after the other, never mixed.
- [ ] `foreman send <build> "text"` from a coordinator: exit 0 and "sent, started" when the build starts; "expired, nothing was typed" when the build stays busy past the timeout.
- [ ] Continue, a model-pin line and a close-out nag do not get Enter when the box holds other text, and none of them types while a queue message is being typed into the same pane.
- [ ] A second Ask on one card, and an Ask on a card that already has an answer note, are both accepted (today the unique index refuses them).
- [ ] A 1900-byte card question that wraps over several rows is entered (the compare joins rows).
- [ ] An Ask that waits is cancelled when its card is answered, and the thread says so.
- [ ] The dispatch skill has no raw `tmux send-keys` for messages to builds.
- [ ] The model check of the state table holds its rules (report: https://claude.ai/artifact/Wa3uxWqNJu5kQygWbn8sPc).
- [ ] `foreman send` from a session that is not the target's coordinator, its build or another coordinator is refused.
- [ ] From outside the code: with a real Claude session and a real Pi build, type a half sentence in the pane, press Ask on its card, finish and send the sentence by hand, and see the question arrive after that turn, not inside the sentence.

## Verification plan

- Seam 1 (existing): the queued-note machine and its monitor, with a fake tmux runner and a fake clock: one test per row of the state table and per kind in the hold table.
- Seam 2 (existing): LiveView tests for the card line, the session page line and the note-to-all result list.
- Seam 3 (existing): CLI tests for `foreman send` results and exit codes.
- Seam 4 (existing): the prompt checks for Claude and Pi, with saved screens that hold a draft, a dialog and an empty box.
- Outside check: the half-sentence run above, recorded as a video in the evidence folder.
- UI evidence: `verify ui` at 1440 and 820, light and dark, before and after, for the three screens.

## Ask-first boundaries

- A force option, or any keystroke into a pane that shows a dialog.
- Deleting or changing text in a pane.
- A second typing attempt for a message whose state is "failed while typing", "not entered" or "sent, not started".
- Starting this work before the session status spec's status tickets are done.
- Dropping the existing queued-notes data. A rename of its table is allowed only with a reversible migration.
- Moving the existing answer paths for board-launched sessions (digit keys, Reply box) into the queue.

## Left to the builder

- The names of the new message kinds and columns.
- How often the sender rechecks a waiting message (the monitor's tick is the default).
- The exit code numbers for the `foreman send` states, inside the scheme of spec 1.
- The wording of the CLI output.
