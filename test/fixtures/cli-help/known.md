# Known examples
`foreman ask decision <id> --question "What about --not-a-flag?" --option A …`
`foreman help ask`
`foreman ask --help`
`foreman help --check <file>...`
`foreman show <id> --overlay --json`
`foreman coordinator --adopt <uuid>`
`foreman doc path report <id> --next`
`foreman wait --any <id> <id> --timeout=10`

```sh
request=$(foreman ask decision <id> \
  --question 'A question' \
  --option A --option-detail 'A=Use A')
foreman wait "$request" --timeout 10
FOREMAN_ACTOR=pi foreman progress <id> "slice green"
foreman ls --no-json | jq --sort-keys .
# foreman not-a-command --bogus is a comment; foreman also-not-a-command
foreman ls --json # --not-a-flag is only a comment
install foreman /some/path --not-a-foreman-flag
tmux -L foreman list-panes
```

~~~bash
foreman answer --body-file <file> --question "Why?"
~~~

    foreman dep add <id> <blocker>

Prose foreman nonexistent --flag is not an example.
`planned: foreman future-command --future-flag` describes a proposal, not an invocation.
