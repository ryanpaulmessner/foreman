# Open Factory Spec compliance

Status: approved by Ryan on 2026-12-10 (card 5acd6982). A cold reader's nine questions are settled in the text. Draft epic: `draft:open-factory-spec` (project `foreman`). Source: the gap analysis page (https://claude.ai/artifact/B8wDpJTGUFos2DVeHU5oeA) and the Open Factory Spec v0.1 (https://github.com/warpdotdev/open-factory-spec, read at its `main` on 2026-12-10). Spec 1 of 4: this one makes foreman read a factory tree. Automations, scorers and benchmarks each get their own spec after it, in that order (card d3947e7b).

## Goal

A valid Open Factory Spec v0.1 tree at the root of the skills repo declares our repositories, workers, models, runner and flow, and foreman reads that tree: its repo rules, its launch settings and its two process state machines come from the tree and from nowhere else.

## Why

Today the factory is defined in five places: `foreman.toml`, skill prose, handoff files, compiled Elixir and shell hooks. foreman reads one of them and has one compiled in. To change the default build model, a repo rule or the order of stages, Ryan or an agent must edit several of them and hope they agree. The Open Factory Spec is a public format for exactly this declaration, so other tools can read our factory and we can read theirs.

Ryan chose the full runtime (card d3947e7b), the skills repo root (card 54e8ac68), one factory for all repos (card c78fbe66), the blueprint as the authority over the state machines (card 18f40fce), and new worker files with handoffs trimmed later by their owners (card 7416170b).

Success for Ryan: he changes one line in the tree (a model, a merge base, an edge), runs one command, and foreman follows it. A second command proves the tree is valid against Warp's schemas.

## Non-goals

- Automations, scorers and benchmarks. Each gets its own spec. The validator checks such files if they exist, but nothing runs them.
- Webhooks, cloud providers, integrations and `networkPolicy`. They are not declared. We cannot enforce a network policy, and an empty one means deny all.
- `mcpServers`. They stay in Ryan's own Claude and Pi settings. Declaring them would make a second copy.
- Runners that provision anything. The one runner file describes the Mac.
- Editing the existing handoff files in the work repo.
- Moving rules out of `CLAUDE.md` files or shell hooks.
- Any change to what the state machines allow. The generated machines must equal today's machines.
- Replacing tmux.
- Any new page, or a change to the layout of a page.
- Anti-goal: a ticket can make a move today's stage machine refuses. Anti-goal: the live board changes before Ryan has verified the whole branch.

## Decisions

1. **One long-lived branch (user).** All work lands on a branch named `open-factory-spec` in the foreman repo and a branch of the same name in the skills repo. Nothing merges to `main` in either repo until Ryan has verified the whole. Each ticket gets its own branch, review and cards; its pull request has the long-lived branch as its base. The board refuses that base by default, so each open-PR card carries the base exception with this decision as the reason. The live board stays on `main`. One final merge card for each repo ends the work.

2. **The tree root is the skills repo root (user).** `factory.yaml`, `workers/`, `stages/` and `runners/` are added beside the existing `skills/` folder. No skill moves. The tree declares `schemaVersion: "0.1"`.

3. **One factory (user).** One `factory.yaml` lists every repository that has a GitHub owner and name. Rules that differ by repository go under an `x-foreman` key on the repository entry: the board key, ticket prefix, ticket store, default ticket kind, merge policy, merge base, try-it paths and document layout. The board key of each repository does not change, so no stored row changes its repo key.

4. **Machine facts stay in `foreman.toml` (agent call).** `foreman.toml` gains the path of the factory root and, for each declared repository, its local checkout path, its code path if there is one, its color and whether it is enabled. It keeps every other table it has today (`[board]`, views, columns, backfill, epics, the top-level merge policy). A `foreman.toml` that names no factory root is read exactly as today, so a board on the new code starts on the old file. A repository with no forge (brand-cms today) cannot be declared in the tree, because the spec requires an owner and a name. Such a repository stays as a full `[[repos]]` entry in `foreman.toml`, and foreman treats it as it does today. When a factory root is named, a repository that is in both places is a config error that names the key.

5. **Four workers (user: the list; agent call: the content).**

   | Worker | workerRole | Harness and model | Prompt holds |
   | --- | --- | --- | --- |
   | `foreman` | `foreman` | Claude Code, no model named | Rules of the main session: triage, hand an epic to a coordinator, ask Ryan through cards |
   | `coordinator` | `custom` | Claude Code, no model named | Rules every coordinator shares: plan, brief, review, commit, cards for push and PR |
   | `builder` | `implement` | inherits the default | The fixed parts of today's build brief: who it is, rules, build loop, report format |
   | `reviewer` | `review` | Claude Code | Today's read-only reviewer agent text |

   `workerDefaults` declares a harness of type `pi` with the model that is the build default today. The usage-limit fallback pairs move from `[board] model_fallbacks` to an `x-foreman` key on `workerDefaults`. No worker declares `spawnableBy`, because the tree has a blueprint.

6. **Existing handoffs are not edited (user).** They keep working. The coordinator worker file ends with one line that tells a coordinator to remove the rules its handoff repeats when it next edits that handoff.

7. **How a worker prompt reaches a session (agent call).** A session is launched for a worker. The launcher resolves harness, model and runner by the spec's inherit rules (factory default, then worker). The worker's prompt text is given to the session at launch, before the task text. For a build, the brief the coordinator writes holds only the task parts (goal, read first, tickets, decisions, done when, report path); the launcher puts the builder prompt in front of it. A caller can still name a model for one launch; that override is recorded on the session with the worker name.

8. **Sessions record their worker (agent call).** A session row gets a worker name. Rows that exist before the change keep an empty worker name until the import of decision 18. The worker name is in the session's JSON from the CLI and the API. No page changes its layout in this spec; showing the worker on the Sessions pages is left for a later change.

9. **Stage prompts point at skills (agent call).** Each blueprint stage that is not a nested scope has a prompt file under `stages/`. The file names the skill that does the stage and the inputs and outputs of the stage. It does not copy the skill's text.

10. **The blueprint is the authority and both machines are generated from it (user).** The blueprint has a root scope staffed by `foreman` and one nested scope staffed by `coordinator`.

    | Scope | Stage | Worker | Machine states it holds | Gate (card kind) |
    | --- | --- | --- | --- | --- |
    | root (epic machine) | `triage` | foreman | `new_draft`, `idea` | |
    | root | `spec` | foreman | `speccing` | `spec_approval` (decision) |
    | root | `tickets` | foreman | `spec_approved` | `break_into_tickets` (decision) |
    | root | `deliver` | coordinator | `ticketed`; holds the nested scope | |
    | deliver (stage machine) | `build` | builder | `queued`, `dispatched`, `building` | |
    | deliver | `review` | coordinator | `reported`, `in_review` | |
    | deliver | `try_it` | coordinator | `committed` | `try_it` (review_ui), `push`, `open_pr` |
    | deliver | `publish` | coordinator | `pr_open`, `merged` | `merge` |

    A gate is on the stage whose states the ticket is in when the card is asked. Push and open-PR cards are asked while a ticket is committed.

    `done` and `abandoned` belong to no stage; they are the ended states of each scope.

    Spec edges, from the moves today's machines make (computed from the generated machine docs at `f358014`):
    - root: `start` to `triage`; `triage` to `spec`; `spec` to `tickets`; `tickets` to `deliver`; `deliver` to `tickets` (the tracker epic was reclassified); `deliver` to `end`.
    - deliver: `start` to `build`; `build` to `review` (the build reported); `review` to `build` (the review sent work back); `review` to `try_it` (committed after review); `build` to `try_it` (the coordinator did the work itself and committed it); `try_it` to `publish` (a pull request opened); `publish` to `try_it` (the pull request closed without a merge); `publish` to `end`.
    - GitHub can also open a pull request while a ticket is in `build` or `review`. Those moves are observed rows with no spec edge, which decision 14 allows.

    The spec's own fields (stages, `to` edges with a plain-language `when`, gates) give the graph. The facts a machine needs and the spec has no field for go under `x-foreman`:
    - on a scope: the machine name, the initial state, the events with their source (claimed or observed), the state groups, the guards by name, and all rows (event, from, to, guard, effects) in today's order, with today's groups. Rows are not split by stage, because the order and the groups decide which row wins;
    - on a stage: the states it holds.
    Edges carry no rows. The house rules of decision 14 are computed from the full matrix.

    Guards stay as named Elixir functions in foreman. The tree names a guard; it does not define one.

11. **What the generator produces (agent call).** A foreman command reads the tree and writes the declaration part of the stage machine and of the epic machine as Elixir source in the foreman repo. That source is committed. It carries the digest of the blueprint it came from. Hand edits are refused: the check in decision 13 generates again and fails on any difference. The machines stay compile-checked, and the generated machine docs stay generated from the compiled machines.

12. **The running board and a changed tree (agent call).** The board reads repositories, workers and gates from the tree when it loads config, and reloads them when the tree changes, as it does for `foreman.toml` today. The machines are compiled, so a blueprint change needs a generate step and a board update. When the digest of the tree's blueprint differs from the compiled digest, the board keeps running on the compiled machines, the Settings page says "The factory blueprint changed. Generate the machines and update the board.", and the factory check fails. When the tree cannot be read or is not valid, the board keeps its last good config and Settings shows the first error with its file, as it does for a bad `foreman.toml`.

13. **One check command (agent call).** `foreman factory check` takes an optional root (default: the configured factory root) and `--json`. It exits non-zero on any finding. It checks, in order:
    1. each file against Warp's JSON Schemas, which are copied into the foreman repo at a pinned commit of the spec repo;
    2. the spec's file rules: UTF-8, one mapping, duplicate keys refused, frontmatter fences, line endings;
    3. the spec's cross-file rules for the factory, workers, blueprint and runners, and for automations, webhooks, scorers and benchmarks if such files exist;
    4. the house rules in decision 14;
    5. the generated machine source equals a fresh generation.
    Each finding names the file, the rule and the fix. The check runs in foreman's test suite, against the tree on the skills branch. The skills repo's commit hook runs it only after the import at the end, when the installed CLI has the command.

14. **House rules that tie the blueprint to the machines (agent call).**
    - Every state of a machine is held by exactly one stage of its scope, or is an ended state.
    - A row with a claimed event that moves a ticket from a state of one stage to a state of another stage must be on a spec edge between those two stages (). A `start` edge needs no row: it names the stage that holds the initial state.
    - A row with an observed event may connect any two states. It records what happened outside foreman.
    - A row into or out of an ended state (abandon, revive, ticket closed, ticket reopened) is a scope row and needs no edge.
    - Every spec edge other than a `start` edge has at least one move in the matrix between its two stages, claimed or observed. An edge to `end` has a move into `done`.
    - Each of the card kinds `review_ui`, `push`, `open_pr` and `merge` is named by exactly one gate. The kinds `decision`, `chore` and `batch` can be used at any stage.
    - A gate's card kind is recorded on the card when it is asked, with the gate name.

15. **Rules the generated stage machine must keep (user's standing rules, restated).** These are rules of the ticket stage machine only. The epic machine has moves that leave its ended states on observed events, and they stay. Where a rule and today's matrix differ, the matrix wins.
    - An agent moves a ticket only along a blueprint edge.
    - A ticket is not committed before a review, unless the coordinator did the work itself.
    - A builder cannot commit a ticket that is not in review.
    - A claimed event that is out of order is refused, with the current stage and the next command.
    - An observed event is never refused.
    - Only a reopen moves a ticket out of `done`; only a revive moves it out of `abandoned`.
    - A ticket reaches `merged` only when GitHub reports the merge.

    A model check of these rules against today's stage machine (design pack, State) found that one stricter rule does not hold today: "only a coordinator can commit". After a review has started, the machine accepts a commit event from any actor, and nothing outside the machine checks the actor. This spec does not change that cell. Closing it is a separate ticket for Ryan to decide.

    The state table is not repeated here. It is the transition matrix in the generated machine docs for `stage` and `epic` at the commit where the long-lived branch starts. Decision 10 changes where the table is declared, not one cell of it.

16. **Runner, secrets (agent call).** One runner file describes the Mac: macOS, its architecture and its OS version, with an `x-foreman` note that foreman provisions nothing. `workerDefaults` names it. `factory.yaml` lists the names of the secrets that sessions and the board read from the environment or from token files. No value and no path to a value is in the tree.

17. **Skill text that the tree replaces (agent call).** The dispatch skill's lines that name the default build model and the fallback models are replaced by a pointer to the tree. The dispatch skill's brief template loses the parts that move to the builder prompt. The launch scripts take a worker name. No other skill changes.

18. **Existing work is not touched until the end; one import task brings it in (user).** Until Ryan has verified the whole branch, nothing in this work changes or interrupts data that holds real work: the live board database, the live `foreman.toml`, ticket files, build documents, handoff files and running sessions. All building and checking uses a preview board with its own database, a copy of the config and a scratch tmux server. This epic's own tickets, build sessions and cards on the live board are normal use and are allowed. The coordinator makes the read-only copies the import ticket needs (a dump of the board database and a copy of `foreman.toml`).

    Order at the end: final merge of both branches, board update on the old `foreman.toml` (which still works, decision 4), import dry run, import real run, then the skills repo commit hook is turned on. The last ticket is an import task. It has a dry run that prints every change and writes nothing, and a real run that Ryan starts through a card after the final merge. It does these things, and each can be run again with no second effect:
    - writes the new `foreman.toml` from the old one (checkout paths, the board table, repositories with no forge) and keeps the old file beside it;
    - checks that every repository key, ticket prefix and rule in the old file has the same value in the tree, and stops with a list if one does not;
    - gives a worker name to existing session rows from their kind and harness (the main coordinator becomes `foreman`, an epic coordinator becomes `coordinator`, a Pi build becomes `builder`, anything else stays empty);
    - gives pending cards of a gate kind their gate name;
    - reports each ticket whose stored stage is not a state of the generated machines. The expected count is zero.
    The gate name is stored in the card's existing facts. The schema change is one added column for the worker name, which can be empty, so a board on `main` and a board on the branch can read the same rows.

## Acceptance checks

1. `foreman factory check` passes on the tree in the skills repo.
2. From outside our code: an independent JSON Schema 2020-12 validator, given Warp's schema files and our `factory.yaml`, each `worker.md` frontmatter and the runner file, reports no error.
3. Baseline: the generated transition matrices for `stage` and `epic` are identical, cell for cell, to the matrices in the machine docs at the commit where the long-lived branch starts. The full foreman test suite has no new failure against the known list.
4. Each of these, made in a copy of the tree, makes the check fail with a message that names the fault: a duplicate key; a second worker with role `foreman`; a stage named `end`; a scope where `end` cannot be reached; a worker that names a runner with no file; a claimed row between two stages with no edge; a state held by no stage; a hand edit to the generated machine source.
5. Changing the default model in `factory.yaml` changes the model of the next build launch with no other edit. The session row shows worker `builder` and the new model.
6. Changing a repository's merge base in `factory.yaml` changes the base the next open-PR card expects for that repository, after a config reload and with no board restart.
7. On a preview board from the branch, with a tree and a `foreman.toml` in the new form: the six repositories show as they do on the live board; brand-cms, which is only in `foreman.toml`, shows and works; a ticket goes from queued to committed through dispatch, report, review and commit; a build session's commit event is refused with the same text as today.
8. A build launched for worker `builder` receives the builder prompt and then the brief. A coordinator launched from the board receives the coordinator prompt.
9. A blueprint change in the tree without a generate step shows the Settings message of decision 12 and fails the check. The board still serves pages.
10. `foreman show <ticket> --overlay --json` and the sessions API give the worker name of a session launched from the branch, and an empty value for a row from before the change. No page differs from `main` except the Settings error text of decision 12.
11. The import task's dry run against a copy of the live database and the live `foreman.toml` prints its changes and writes nothing. Its real run on that copy gives: the same six repositories with the same keys and rules, zero tickets with an unknown stage, and a second run that reports no change.
12. From the start of the branch to the final merge card, the live board database has no row written by the new code (this epic's own tickets, sessions and cards are normal board use), and the live `foreman.toml`, the handoff files and the ticket files of other epics have no edit from it.

## Verification plan

- Seams, highest first: the `foreman factory check` command on fixture trees (one valid, one for each fault in check 4); the generator's output compared with the committed machine docs; the config loader given a tree plus a `foreman.toml`; the launch command line that `pi-window` and the session launcher build for a worker (their existing tests).
- Check 2 runs one time, by the coordinator, with a validator in a throwaway environment under `/private/tmp`. It is not added to the repo's dependencies.
- Checks 7 to 10 run on a devserve preview of the branch with its own database, a copy of the tree and a scratch tmux server. Browser checks are headless. Screens are checked at 1440x900, 820x1180 and 390x844.
- The Settings message of decision 12 is a config error text and shows in the place where a config error shows today. No page file changes, so no ticket needs a try-it card. If a builder finds that a page file must change, that is an ask-first boundary.
- The final whole-branch verification before the merge cards: every acceptance check again on the head of both long-lived branches, and the foreman health check against the known failure list.

## Ask-first boundaries

- Any merge of either long-lived branch into `main`, and any update of the live board or the installed CLI.
- Any read-write use of the live board database or any edit to the live `~/.config/foreman/foreman.toml` before the final merge. The real run of the import task is one card that shows the dry run's output.
- Any edit to a handoff file, a `CLAUDE.md`, a shell hook, or Ryan's Claude or Pi settings.
- Adding a dependency to foreman (for YAML duplicate-key detection or JSON Schema), or installing any tool on the Mac.
- Any generated machine that differs from today's matrix.
- Declaring a repository that is not in `foreman.toml` today, or giving brand-cms a remote.
- Sending anything to Warp or to the spec repo.
- Any change to a page file.

## Left to the builder

- The exact key names under `x-foreman`, within the shape of decision 10, and how rows that share an edge are grouped.
- How the YAML reader detects duplicate keys, and which JSON Schema 2020-12 library validates, subject to the dependency boundary above.
- The name and location of the generated source and of the generate command.
- How the worker prompt is given to each harness at launch.
- The list of secret names, found from the launch code and config.
- The wording of check findings, in the house plain style.
- Ticket order inside the branch, as long as the tree and check come first and the machine generation has the matrix comparison from its first commit.
