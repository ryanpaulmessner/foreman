---
id: fm-jsa
title: "One safe way to type into a pane: one queue, empty-prompt check, delivery result"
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

Spec: `docs/specs/safe-send.md` (approved by Ryan 2026-12-02, card fdc91b66). Design pack: `docs/specs/safe-send.design.md`. Model check: https://claude.ai/artifact/Wa3uxWqNJu5kQygWbn8sPc. Mockup: https://claude.ai/artifact/PVy8QRMD668iZvRELPuLbe. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, group B). Built after the session status epic fm-w7e.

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

## Ask-first boundaries

- A force option, or any keystroke into a pane that shows a dialog.
- Deleting or changing text in a pane.
- A second typing attempt for a message whose state is "failed while typing", "not entered" or "sent, not started".
- Starting this work before the session status spec's status tickets are done.
- Dropping the existing queued-notes data. A rename of its table is allowed only with a reversible migration.
- Moving the existing answer paths for board-launched sessions (digit keys, Reply box) into the queue.
