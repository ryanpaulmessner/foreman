# Ticket breakdown: Open Factory Spec compliance

Spec: `docs/specs/open-factory-spec.md` (approved, card 5acd6982). Design pack: `docs/specs/open-factory-spec.design.md`.

One epic in the foreman repo. Tickets 1, 4 and 8 are in the skills repo and are attached to the epic on the board. Every ticket builds on the long-lived `open-factory-spec` branch of its repo (spec decision 1). Nothing reaches `main` before ticket 11.

## Tickets

1. **The factory tree, without machine rows** (skills repo)
   - Blocked by: none.
   - Delivers: `factory.yaml` with repositories and their `x-foreman` rules, secret names, worker defaults; four worker files; the Mac runner file; the blueprint graph (stages, edges, gates) and the stage prompt files. An independent JSON Schema validator reports no error on it (acceptance check 2). No machine rows yet.

2. **`foreman factory check`: schemas and the spec's own rules** (foreman repo)
   - Blocked by: none. Can run beside ticket 1.
   - Delivers: the command with `--json`, Warp's schemas copied in at a pinned commit, a YAML reader that refuses duplicate keys, the frontmatter rules, and the spec's cross-file rules. One valid fixture tree and one fixture for each fault of acceptance check 4 that is a spec rule. Holds the dependency question (YAML duplicate keys, JSON Schema library), which is ask-first.

3. **Generate the stage and epic machines from a blueprint** (foreman repo)
   - Blocked by: 2.
   - Delivers: the `x-foreman` machine format (decision 10), the generate command, generated declarations with the blueprint digest, the house rules of decision 14 in the check, and the test that the generated matrices equal today's, cell for cell (acceptance check 3). Uses a fixture tree in the foreman repo. Keeps the rules of decision 15; the TLA+ model from the design pack goes in its evidence. This is the riskiest ticket, so it starts as soon as 2 is done.

4. **Machine rows in the real tree** (skills repo)
   - Blocked by: 1, 3.
   - Delivers: the blueprint in the skills tree carries the machine rows in the format ticket 3 fixed. `foreman factory check` passes on the real tree, and the generated source from the real tree equals the committed source (acceptance check 1).

5. **The board reads repositories and rules from the tree** (foreman repo)
   - Blocked by: 2.
   - Delivers: a factory root in `foreman.toml`; repositories and their rules come from the tree, checkout paths and no-forge repositories from `foreman.toml`; a `foreman.toml` with no factory root works exactly as today; reload on a tree change; the two Settings error texts of decision 12 (acceptance checks 6, 9 and the repository part of 7).

6. **Sessions are launched for a worker** (foreman repo)
   - Blocked by: 5.
   - Delivers: the worker name column on sessions; a resolve command that gives harness, model, runner and prompt for a worker by the spec's inherit rules; the board's session launcher starts a coordinator with the coordinator prompt; dispatch records the worker; the usage-limit fallback pairs come from the tree (acceptance checks 5, 10 and the board part of 8).

7. **Cards carry their gate** (foreman repo)
   - Blocked by: 5.
   - Delivers: a card of kind `review_ui`, `push`, `open_pr` or `merge` records the gate name from the blueprint when it is asked; the check fails when one of those kinds is named by no gate or by two.

8. **Launch scripts and the dispatch skill use workers** (skills repo)
   - Blocked by: 1, 6.
   - Delivers: the launch scripts take a worker name and call the resolve command; the builder prompt goes in front of the brief; the brief template loses the parts that moved to the builder prompt; the dispatch skill points at the tree for the default and fallback models (the build part of acceptance check 8).

9. **Import task** (foreman repo)
   - Blocked by: 5, 6, 7.
   - Delivers: the dry run and the real run of decision 18, tested against a copy of the live database and the live `foreman.toml` that the coordinator makes (acceptance check 11). The real run on live data is not part of this ticket.

10. **Formal check of the generated machines** (foreman repo)
    - Blocked by: 3.
    - Delivers: a repo-local verify skill for the property "the generated machine has the same transition matrix as the machine it replaced", made with `create-formal-verification-skill`. You start that skill; the ticket holds the property and the model.

11. **Verify the whole and go live** (foreman repo, coordinator task)
    - Blocked by: 4, 8, 9, 10.
    - Delivers: every acceptance check again on the heads of both long-lived branches, the health check against the known failure list, and proof for acceptance check 12. Then, each on its own card: the final merge of each branch, the board update, the import real run, and turning on the skills commit hook.

Outside the epic and outside the branch:

12. **A builder can commit a ticket after a review has started** (foreman repo, bug, no parent)
    - The finding from the model check. The ticket states the gap and asks for your decision; it changes nothing by itself.

## What can run at once

Tickets 1 and 2 start now, side by side. After 2: tickets 3 and 5 side by side. After 5: tickets 6 and 7 side by side.

## Questions

- Does the granularity feel right? Ticket 3 is the largest; ticket 7 is the smallest.
- Is each blocking edge a real gate?
- Should any tickets merge or split?
