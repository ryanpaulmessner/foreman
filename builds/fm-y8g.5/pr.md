## Summary

Last code ticket of the epic "a CLI that tells the truth".

```text
foreman help                     all 56 commands, one line each
foreman help <command>           usage, flags, and exit codes for the card commands and wait
foreman <command> --help         the same
foreman help --check <file>...   reads Markdown, finds each foreman example,
                                 prints file:line for an unknown command or flag, exits non-zero
```

All of it comes from one table (`lib/foreman/cli_help.ex`). A test fails when a parser accepts a flag the table does not list, or the table lists a flag no parser accepts. The command reference in `docs/sessions/bb-cli.md` is generated from the table and a test fails when it is stale. The parsers accept exactly what they accepted before. `help` never calls the board.

## Evidence

- **Before:** no help; a wrong flag gave a bare usage line.
  **After:** both help forms for every command exit 0 with no board call, from the built CLI with no token. A parser-only flag and a table-only flag each fail the guard test (mutation runs in `builds/fm-y8g.5/evidence/`).
- `help --check` on the current foreman and dispatch skill files: no findings.
- 50 touched tests pass. Full suite: 1962 tests, the same 27 failures as the base (`builds/fm-y8g.5/report.md`).

## Merge Danger

**Door:** two-way

**Blast Radius:** none

Adds a command and docs. This branch also merged `main` once (to pick up the session explain command); that merge commit is in the history.
