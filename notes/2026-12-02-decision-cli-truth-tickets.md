# Ticket breakdown: A CLI that tells the truth

Spec: `docs/specs/cli-truth.md` (approved 2026-12-02). Design pack: `docs/specs/cli-truth.design.md`. Draft epic: `draft:cli-truth`.

Nothing is published yet. Each ticket is one Pi build in its own worktree.

## Tickets

1. **Named results in the delivery machine**
   - Blocked by: none.
   - Delivers: the CLI tells "not sent" from "sent, no answer". The delivery machine gets the two new events in place of `unavailable`. Every board command ends with one kind (`saved`, `refused`, `out_of_order`, `queued`, `not_saved`, `unavailable`, `usage`), with `kind`, `message` and `hint` in the JSON and `error:` / `hint:` lines on stderr. The old `warning` key stays. "Not saved" is printed only when nothing reached the board and the spool write failed. No exit code changes. Covers spec decisions 1, 2 and the delivery table rows that do not need the confirming state; rules R1, R3, R4.

2. **Confirm a slow ask with the same request id**
   - Blocked by: 1.
   - Delivers: for the card commands (`ask`, `ask update`, `withdraw`, `card-reply`, `answer`, `epic` events), a reply timeout starts the confirming state: the CLI sends the same request again inside a 40 s budget and reads the stored result. When the budget ends it writes the spool and ends `unknown` with the hint `foreman wait <id>`. Stage events keep the 2 s limit. Covers decisions 3, 4, 5; rules R2, R5. Acceptance includes: a board that answers after 5 s gives `saved` and one card; `ask review_ui` with a 6 MB video never gives `not_saved`.

3. **Token and HTTP status results**
   - Blocked by: 1.
   - Delivers: no token gives `token_missing` and names `FOREMAN_TOKEN_FILE`; 401 and 403 give `token_rejected`; 413 gives `too_large`; a 5xx counts as "sent, no answer". Each message says if the write was queued. Covers the token rows of decision 1 and closes the wording part of fm-ua3.16.

4. **Exit codes for ask and wait**
   - Blocked by: 2, 3.
   - Delivers: the card commands and `wait` return the codes in decision 6 (0, 2 to 10). `wait` keeps polling for 60 s when the id is not found yet. Stage events and the not-queued commands keep their codes; a test proves `report` and `commit` are unchanged. Covers decisions 6 and 7.

5. **`foreman help` from one command table**
   - Blocked by: none. (It edits the same CLI files as ticket 4, so the two do not run at the same time.)
   - Delivers: `foreman help`, `foreman help <command>` and `<command> --help` for every command of every parser; a generated command reference in `docs/sessions/bb-cli.md` with a test that fails when it is stale; a test that the table and the parsers list the same flags; `foreman help --check <file>` that fails on an unknown command or flag in a doc example. Covers decision 8.

6. **Skills use the new results (skills repo)**
   - Blocked by: 4, 5.
   - Delivers: the `foreman` and `dispatch` skills list the kinds and codes, and say "after `unknown` or `queued`, wait on the id; never ask again". The skills repo's check runs `foreman help --check` on its skill files. This ticket is filed in the skills repo (`sk-`) and attached to this epic. Covers decision 9.

7. **Prove it on the live board and close the old tickets**
   - Blocked by: 4.
   - Delivers: the 20-ask script against a scratch board with an injected reply delay; the CLI install chore card for Ryan; then the same script once against the live board under load. Evidence in the ticket's evidence folder. Closes fm-nqk, fm-ua3.14, fm-ua3.16, fm-vg2, fm-ua3.8 and ticks acceptance item 2 of fm-hwc. Covers decision 10 and the outside acceptance check.

## Order

Tickets 1 → 2 and 3 (parallel) → 4 → 7. Ticket 5 can start after 1 and runs when 4 is not running. Ticket 6 is last.

## Questions for Ryan

- Is the size right (too coarse or too fine)?
- Is each "blocked by" a real gate?
- Should any tickets merge or split?
