---
id: fm-df9
title: "Sessions navigation: peek, keys and a go-to picker"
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

Spec: `docs/specs/sessions-navigation.md` (approved by Ryan 2026-12-02, card ed69a873). Design pack: `docs/specs/sessions-navigation.design.md`. Model check: https://claude.ai/artifact/3PKxKT8mCmqj55ffPvYwUt. Mockup: https://claude.ai/artifact/1u1XUQfuUnRpNJPcw5CGnA. From the herdr comparison (`notes/2026-12-02-research-herdr-comparison.md`, group D).

## Goal

Ryan can look at any session's live output without leaving the page he is on, move through sessions and cards with the keyboard, and jump to a session by typing part of its name.

## Why

To see what a session is doing, Ryan opens its page (and loses his place in Needs you or the tree) or goes to the terminal. With about 20 sessions he does this many times an hour. The board has no keyboard keys at all, so every move is a mouse move, and finding one session means reading the tree. Ryan chose "Keys and picker" on card c394e5a8.

Success for Ryan: from a card in Needs you he sees what the asking session shows, answers, and is still on the card; and he reaches any session in two or three keystrokes.

## Non-goals

- A command palette that lists actions.
- Changing the keys, or key chords with Ctrl, Alt or Cmd (one exception: Cmd+K or Ctrl+K also opens the picker).
- Typing into a session from the peek panel or the picker.
- Making session names inside terminal output into links.
- More than one peek at a time, or a peek that stays open as a second column.
- Phone width.
- Anti-goal: a key that does something while Ryan types in a text box.

## Acceptance checks

- [ ] From an open card in Needs you, click the session name in "Asked by": the peek opens with live output within 2 s; Esc closes it; the card is still open with its text box content kept.
- [ ] The peek's output changes while the pane changes, and the board stops reading that pane within 2 s after the peek closes or the browser tab is hidden (count the tmux captures).
- [ ] A reload with `?peek=<id>` shows the same peek; Back closes it.
- [ ] A peek of an ended session shows its saved screen.
- [ ] `j` and `k` move a visible highlight through the Sessions tree in the order drawn and skip folded rows; Enter opens the session page; Space opens the peek.
- [ ] With the cursor in the card's text box, in Send message, or in the picker's box, pressing `j`, `n`, `g`, `?` types the letter and does nothing else.
- [ ] `n` with two pending cards opens the first, then the second; with no cards and one Done session it opens that session's peek.
- [ ] `/` opens the picker; typing three letters of a session name leaves that session on top; Enter opens its page; Shift+Enter opens its peek.
- [ ] In the picker, `w` then Space shows only sessions that wait on Ryan, with a chip; Backspace removes it.
- [ ] `?` lists every key in decision 2, and a test fails when a key is added to the handler and not to the list.
- [ ] Esc with the picker open over a peek closes the picker only; a second Esc closes the peek.
- [ ] All three panels can be used with the keyboard alone, keep focus inside while open, and give it back to where it was when they close.
- [ ] The model check of the panel table holds its rules (report: https://claude.ai/artifact/3PKxKT8mCmqj55ffPvYwUt).
- [ ] On Needs you with the document panel open and a peek over it, one Esc closes the peek and the document panel stays; a second Esc closes the document panel.
- [ ] With the request drawer open, Esc closes the drawer only.
- [ ] On a session's own page there is no Peek button for that session, and opening a peek of another session there starts one reader for that other pane only.
- [ ] The session page's output tab works as before (its existing tests pass unchanged).
- [ ] From outside the code: Ryan does his next five card answers using peek and `n` only, without the terminal for a look, and says where it got in his way.

## Ask-first boundaries

- Any key that acts while a text box has focus, or any key chord beyond Cmd+K / Ctrl+K.
- Sending text or keys to a pane from the peek or the picker.
- A pane read faster than one time per second, or for a peek that is not open.
- Adding a JavaScript package setup, a JavaScript library or a JavaScript test runner to the foreman repo.
- A change to how the session page's output tab behaves (moving its reader steps to a shared place is allowed; a visible change is not).
