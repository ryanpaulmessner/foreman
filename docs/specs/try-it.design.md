# Design pack: Try it before push

Spec: `docs/specs/try-it.md` · Drawn at: foreman f38f3b1 · Legend: green = added, amber = changed, red = removed

## Data

No new table and no migration. The new data rides in existing JSON columns and in config.

```mermaid
erDiagram
    approval_requests {
        uuid id
        text kind "push, review_ui, ..."
        text bead_id
        text state "Request machine"
        jsonb facts "~ review_ui: + url, + walkthrough, + video, + sha, + preview. push: + no_try_it"
        jsonb outcome "review_ui answer: Works or Found a problem"
    }
    repos_config {
        text key
        text path
        table docs "allow, legacy"
        table try_it "+ paths (globs)"
    }
    repos_config ||--o{ approval_requests : "repo_key"
```

From: `Foreman.Request` schema and `Foreman.Config.Schema` `[[repos]]` entry, at f38f3b1. `repos_config` is the `[[repos]]` table in `foreman.toml`, not a database table.

| Change | Reversible | Backfill | Rows affected |
| --- | --- | --- | --- |
| `facts` keys on new review_ui and push requests | yes, old rows lack them | none | new requests only |
| `try_it` key in the config schema | yes | none | none; a repo without it has no gate |

## State

### Request machine: unchanged

`Foreman.Request` keeps its states and events (`ask`, `answer`, `update`, `card_question`, `facts_changed`, …, from `lib/foreman/request.ex` at f38f3b1). The gate is a **validation** on `ask push` (`Foreman.Requests.Push.validate/2`), like `human_merge_base_branch`, so it refuses before the request is created. The review_ui answer list changes by facts (url present → Works / Found a problem), in `Foreman.Requests.ReviewUI`.

### Preview check: new machine (proposed)

```mermaid
stateDiagram-v2
    classDef added fill:#d1fae5,stroke:#059669
    [*] --> unchecked: card asked with url
    unchecked --> up: check_ok
    unchecked --> down: check_failed
    up --> down: check_failed
    down --> up: check_ok
    up --> stopped: card_left_pending
    down --> stopped: card_left_pending
    unchecked --> stopped: card_left_pending
    stopped --> [*]
    class unchecked,up,down,stopped added
```

Drawn by hand from the spec (Decision 6), not model-checked with `statechart`; the machine is three states with no guards. Events:

| Event | Fired by | Guard |
| --- | --- | --- |
| check_ok / check_failed | the url check on the existing worker cadence (observed) | card is pending |
| card_left_pending | Request leaves `pending` (answered, withdrawn, superseded) | none |

Rules: Works is allowed only in `up`. A check never changes the Request's state. `stopped` takes no further checks.

## Flows

### Main flow: build → try → push

```mermaid
sequenceDiagram
    participant B as Build session (pi)
    participant C as Coordinator
    participant D as devserve
    participant F as foreman board
    participant R as Ryan
    B->>C: report with Try it steps and seed command
    C->>D: devserve up (owner try-it-TICKET), from the build worktree
    C->>D: run seed against the preview DB
    C->>D: walkthrough record (headless, video, every check present)
    C->>F: ask review_ui --url --walkthrough --video --sha T --image ...
    F->>F: Request ask, PreviewCheck unchecked
    loop every check
        F->>D: GET url
        F->>F: PreviewCheck check_ok or check_failed
    end
    opt Ryan asks for a live walkthrough
        C->>D: Claude in Chrome: new tab, step by step, narrated in chat
    end
    R->>D: tries it himself, or replays with walkthrough play
    R->>F: answers Works
    F->>F: Request answer, PreviewCheck card_left_pending
    C->>F: ask push --sha P
    F->>F: Push.validate: UI files in base..P? a Works T with same UI files as P?
    F-->>C: request id
    R->>F: approves push
    C->>D: preview-cleanup try-it-TICKET
```

### Failure path: Found a problem, then a UI change after the try

```mermaid
sequenceDiagram
    participant C as Coordinator
    participant F as foreman board
    participant B as Build session
    participant R as Ryan
    R->>F: Found a problem (note)
    F-->>C: answered, outcome Found a problem
    C->>F: changes TICKET (Ticket: request_changes)
    C->>B: fix round
    B-->>C: new report, new sha T2
    C->>F: new review_ui card on T2 (new preview)
    R->>F: Works on T2
    C->>C: merges main, edits a LiveView file, sha P
    C->>F: ask push --sha P
    F-->>C: refused try_it_missing (UI file changed after T2)
```

## UI

Changed screen: the review_ui card in Needs you and on the request drawer (`ForemanWeb.Components.RequestCard`, `ReviewImages`). The push card gains one warning line.

States and copy are in the spec's "Card states and copy" table: pending with preview up, pending with preview down (`The preview is not running. Ask <session> to start it again.`, Works disabled), not yet checked, answered (`Works` / `Found a problem: <note>`, short sha, time). Push card: `Not tried: <reason>`.

Mockup: skipped. The card keeps its current layout and adds a link, a numbered list and one state line inside it. The builder's screenshots of each state, at 1440 and 820 in light and dark, go on this ticket's own try-it card. That card is the first real use of the feature (acceptance check 11).
