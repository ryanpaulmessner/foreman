## Summary

Third ticket of the epic "a CLI that tells the truth".

```text
no FOREMAN_TOKEN_FILE, or the file cannot be read
    -> token_missing   "FOREMAN_TOKEN_FILE is unset or unreadable; command queued for replay"
                       hint: zsh -i -c 'foreman ...'
board answers 401 or 403
    -> token_rejected  "board rejected the token; stop and report; ..."
board answers 413
    -> too_large       "command is too large; send less; ..."
```

Each message ends with "command queued for replay" or "command was not queued". Spool behaviour, request ids and exit codes do not change. A 401, 403 or 413 is a final answer: a card command does not resend it. The token, the file's content and its path never show in output.

## Evidence

- **Before:** a shell with no token printed "foreman unavailable", which sends agents to check a board that is up.
  **After:** the built CLI run with an empty environment prints `token_missing` and names `FOREMAN_TOKEN_FILE` (`test/foreman/cli_transport_test.exs:71`).
- 169 touched tests pass. Full suite: 1812 tests, the same 27 failures as the base (`builds/fm-y8g.3/report.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** agents

New wording and three new `kind` values for cases that said "unavailable" or "refused" before.
