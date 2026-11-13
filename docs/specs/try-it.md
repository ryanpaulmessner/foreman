# Try it before push

Draft: `draft:try-it` (project foreman). Design pack: `try-it.design.md`.

## Goal

Before a user-facing change is pushed, Ryan goes through the built commit on a running preview, guided by a walkthrough that Claude drives live in his Chrome and that he can replay later, and answers Works. The board refuses the push until he has.

## Why

Ryan approves features without using them. Builds take screenshots and start previews, but close-out removes the previews before the review card reaches him. A screenshot card asks "does it look right", not "does it work". He wants a manual test to be a required part of the process for everything user-facing, not a habit that gets skipped. He often lacks the context to know what changed, so the test comes with a guided walkthrough that says what changed and why at each step, and that he can replay.

Success: every user-facing push on the board has a "Works" answer from Ryan on a live preview of that commit, or a stated reason why not that he saw on the push card.

## Non-goals

- The board does not start, stop or restart previews. Coordinators do, with devserve.
- The walkthrough is not a test suite. Its recording run fails loudly when a step's check is missing, but it does not replace LiveView tests or `verify ui`.
- The board does not launch browsers. Replay from the card is a command to copy, plus the saved video.
- No change to the merge card, the open_pr card or human-merge rules.
- No gate on commits or on non-user-facing tickets.
- The 8 work previews that are still running today are not removed by this work. They are listed to Ryan once, and he decides.
- Failure that still "works": a gate that a coordinator meets by posting the card with a dead link or no steps. The card must refuse that (Decisions 3 and 6).

## Decisions

1. **Board gate on push** (user). `ask push` for a ticket whose change is user-facing (Decision 2) is refused with `try_it_missing` unless a tried commit covers the pushed commit (Decision 4). The refusal names the UI paths changed and the command to post the card.
2. **User-facing = changed paths, per repo** (user). A repo entry in `foreman.toml` gets `try_it = { paths = [<globs>] }`, using the same globs as `docs.allow`. A change is user-facing when `git diff --name-only <merge-base of base and push sha>..<push sha>` in the push worktree matches a glob. The board works out the base itself, by the same rule `open_pr` uses (agent call): the head of an open PR for a recorded blocker of this ticket, else the repo's `merge_base`, else the forge default branch. So a stacked child with no UI change of its own is not gated. A repo with no `try_it` key has no gate. First values (agent call; the builder confirms them against each repo's tree):
   - foreman: `lib/foreman_web/**`, `assets/**`
   - work: `lib/report_system_web/**`, `assets/**` (paths are relative to the push worktree, a ReportSystem checkout)
3. **One card: the review_ui card gains a live preview** (user). `foreman ask review_ui` takes new flags: `--url <preview url>`, `--walkthrough <file>` (Decision 13), `--video <file>` and `--sha <full sha>`. The card's numbered steps come from the walkthrough; the board stores a copy of the file in the facts, so a later edit does not change the card. Screenshots stay on the same card.
   - With `--url`, the card's answers are **Works** and **Found a problem**, and comments per screenshot still come back in `note`. Without `--url`, the card is today's screenshot card (Looks right / Change it), which does not satisfy the gate.
   - `--url` needs `--walkthrough` (user: required) with at least one step, and a `--sha`; otherwise the ask is refused `card_unclear`. `--video` is optional at the board, required by the dispatch skill. The URL must be `http://localhost:<port>` or `http://127.0.0.1:<port>`.
   - The sha must be a commit in the repo (the board checks it the way push checks `expected_sha`).
4. **What a "tried commit" is** (agent call). A review_ui card in the same repo, with a url and a sha T, answered Works. The card may be on any ticket in that repo, because one commit can cover several tickets. It covers push sha P when the tree diff `git diff --name-only T P` (no ancestry needed) matches no UI glob: the UI files are the same at T and P. So merging main, rebasing, or changing only non-UI files after the try needs no new try. A change to a UI file does.
5. **Exception, shown to Ryan** (agent call). `foreman ask push … --no-try-it "<reason>"` skips the gate. The push card shows `Not tried: <reason>` above the push details, styled as a warning. The reason is required and must not be empty. No exception is possible without Ryan seeing it on the card he approves.
6. **Preview state on the card** (agent call). While the card is pending, the board checks the url with a short HTTP GET at least once a minute. Where that runs is left to the builder; no current worker polls pending requests.
   - Answers: the card shows **Open preview** (opens a new tab) and the numbered steps.
   - Does not answer: the card shows `The preview is not running. Ask <session> to start it again.` with the card-question box, and Works is disabled. Found a problem stays enabled.
   - Checking: before the first check, the link shows with no state line.
   The result lives on a declared machine, not a status field: `unchecked → up | down`, with `up ↔ down` on each check result. It stops when the card leaves pending. Rules: Works is allowed only in `up`; a check never changes the card's own state.
7. **Preview lifetime** (agent call). The coordinator starts the try-it preview from the build worktree with `FOREMAN_SESSION=try-it-<ticket>` (owner `try-it-<ticket>`). Build close-out removes only previews owned by the build name, so this one stays up after the build window is gone. The coordinator removes it with `preview-cleanup.py try-it-<ticket>` when one of these happens:
   - the ticket's push is done;
   - a new try-it card replaces it after Found a problem (the next round starts its own);
   - the ticket is abandoned.
   `preview-cleanup.py --list-stale` lists `try-it-*` previews whose ticket is closed, abandoned or pushed. The coordinator runs it at session start (orient) and removes what it lists.
8. **Foreman joins devserve** (agent call; Ryan approves by approving this spec). Register the foreman app in devserve's `apps.toml`, so its previews start like work's: their own port and database, the web role only (no worker), and stub `claude`/`pi` first on PATH, as the fm-9mm.24 preview did by hand. It needs operator approval, which this spec asks for.
9. **The builder hands over the walkthrough and the seed** (agent call). The build brief asks for `builds/<ticket>/walkthrough.json` (Decision 13) and names it in the report:
   - an intro: what changed, for someone who has not read the ticket;
   - 3 to 8 steps covering the main path and the most likely failure;
   - one seed command per state the steps need, run against the preview's database. Its form is left to the builder per repo, for example a `mix run` script in the worktree.
   The coordinator runs the seed against the try-it preview, then the recording run (Decision 14), before posting the card.
10. **Found a problem** (agent call). The coordinator treats the note like a Critical review finding: `foreman changes <ticket>`, the work goes back to the build session, and the next round ends with a new card on the new sha. The old card is not reused.
11. **Skills change in one place each** (agent call). dispatch close-out gets the try-it step after the commit and before `ask push`, so T is a real commit. The coordinator checks that the worktree is clean at T, then starts the preview from it, runs the seed, runs `walkthrough record`, posts the card with the video and waits. The brief template gets the `## Try it` report block. The foreman skill's review_ui row gets the new flags, and the push row gets `--no-try-it`. The pi-window brief is unchanged apart from the template.
12. **Human-merge repos** (agent call). The gate is the same: it applies to the push, before the PR. Work previews need Ryan signed in to the dev app in his browser. Localhost cookies are shared across ports, so one sign-in should cover all previews; an acceptance check confirms it.
13. **Walkthrough file** (agent call on the shape; user: required). JSON, one per ticket:
    - `intro`: two to four sentences on what changed and why;
    - `seed`: list of commands, run from the worktree with the preview's database settings;
    - `steps`: each has `say` (what this step shows, plain words), `changed` (what is new or different here; empty when nothing is), `do` (a list of actions: `goto <path>`, `click <selector>`, `fill <selector> <text>`, `wait <selector>`), `see` (what Ryan should see) and `check` (a selector that must be present after `do`).
    Paths are relative, so one file plays against any preview port. Selectors use the DOM ids the code already has.
14. **Walkthrough player and recorder** (user: player and video). A `walkthrough` skill in the skills repo, with a script on Playwright (already used by builds for screenshots):
    - `walkthrough play <file> --url <base>` opens a visible browser on the preview with a side panel: the intro, then each step's `say`, `changed` and `see`, with Back and Next. Next runs the step's `do`; Ryan can click anywhere in the page at any time. The panel is injected by the player, so the app is not changed.
    - `walkthrough record <file> --url <base> --out <dir>` runs all steps headless, saves a video, and fails naming the step whose `check` is missing. The coordinator runs it before posting the card; a failure goes back to the builder like a review finding.
    - The card shows the video (served like the review images, `.webm` added to the allowed types) and the play command with a Copy button.
15. **Live walkthrough** (user: Claude drives Ryan's Chrome). The `walkthrough` skill also tells the coordinator how to walk Ryan through it live with Claude in Chrome: open a new tab on the preview, give the intro in chat, then per step say what it shows and what changed, do it, and wait for Ryan before the next step. Ryan can stop, ask, or click himself. It runs when Ryan asks for it (in chat, or with a card question "walk me through it"), never on its own. The card says: `Ask <session> to walk you through it, or run the player.`

### Card states and copy (review_ui with a url)

| State | Shows | Answers |
| --- | --- | --- |
| Pending, preview answers | Question; What / Part of / Why now; the walkthrough intro; `Open preview` link; numbered steps (say, see); video; play command with Copy; `Ask <session> to walk you through it, or run the player.`; screenshots grouped by width and theme | **Works**, **Found a problem** (note required) |
| Pending, preview does not answer | Same, plus `The preview is not running. Ask <session> to start it again.` | Works disabled; Found a problem |
| Pending, not yet checked | Same, no state line | Works, Found a problem |
| Answered | `Works` or `Found a problem: <note>`, the sha it was tried on (short), time | none |

Push card with an exception: `Not tried: <reason>` as a warning line above the push details.
Refused push (CLI output): `try_it_missing: <ticket> changes <n> UI files (<first 3>). Post a review_ui card with --url, --step and --sha, or pass --no-try-it "<reason>".`

## Acceptance checks

1. In a scratch foreman repo with `try_it` set, `ask push` for a ticket that changed `lib/foreman_web/x.ex` is refused with `try_it_missing` (before: accepted).
2. After a url card on sha T is answered Works, `ask push` at T is accepted. After merging main (no UI files) on top, or after a rebase onto main, the push at the new sha is accepted. After also changing a UI file, it is refused. A Works card on another ticket in the same repo at the same sha also satisfies it.
3. A url card answered Change-it / Found a problem, or a card without a url, does not satisfy the gate.
4. `--no-try-it "<reason>"` is accepted, and the push card shows `Not tried: <reason>`. `--no-try-it ""` is refused.
5. A repo with no `try_it` key: push behaves exactly as today (existing push tests unchanged).
6. `ask review_ui --url` with no `--walkthrough`, an empty walkthrough or no `--sha` is refused `card_unclear`; a non-localhost url is refused.
6a. `walkthrough record` on a scratch foreman preview saves a video and exits 0; after removing the element one step checks, it exits non-zero and names that step. `walkthrough play` shows the panel, and Next runs each step.
6b. Live: the coordinator walks Ryan through one feature in his Chrome from the walkthrough file (part of check 11).
7. Card rendering: with the preview up, the card shows Open preview and the steps. After `devserve down`, within 60 s the card shows the not-running line and Works is disabled. Screenshots at 1440 and 820, light and dark.
8. Lifetime, from outside the code: dispatch a scratch foreman build, close it out, kill its window. The try-it preview URL still answers, and `devserve ls --json` shows owner `try-it-<ticket>`. After the push, `preview-cleanup.py try-it-<ticket>` removes it.
9. `devserve up` works for foreman: it prints a URL, and the preview's environment has the web role only and stub agents first on PATH.
10. Work: in Ryan's browser, two report_system previews on different ports both open signed in after one sign-in. If not, Decision 12 changes before work's `try_it` key is added.
11. First real use: the next user-facing foreman ticket goes through the full loop, and Ryan answers the card from the preview.

## Verification plan

- **Context tests** at `Foreman.Requests.Push.validate/2` (gate, exception, coverage rule) with a scratch git repo, and at the review_ui ask validation (flags). These are the existing seams for push and card facts.
- **LiveView tests** for the card states (`#review-try-it-<id>`, preview state line, Works disabled).
- **Config test** for the `try_it` key in the schema.
- **Skills:** `test_pi_window.py`-style check that the brief template has the Try it block; preview-cleanup tests for `--list-stale`.
- **Manual:** acceptance checks 8 to 11, run by the coordinator, plus Ryan for 10 and 11.

## Ask-first boundaries

- Registering an app in devserve's `apps.toml` beyond foreman.
- Adding the work repo's `try_it` key before check 10 passes.
- Removing any preview not owned by `try-it-*` or by a build's own name.
- Any board feature that starts or stops processes.
- Changing the answers of screenshot-only review_ui cards.

## Left to the builder

- The exact shape of the stale-preview listing and how orient calls it.
- How the url check is scheduled inside the existing worker (a new tick in an existing monitor, or its own).
- The foreman devserve registration details (port range, data mode), within Decision 8.
- The seed command form per repo.
