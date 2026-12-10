---
id: fm-30p
title: "deploy/board-update: fails at migrations under another toolchain after the merge, and --cli installs a CLI that cannot start"
type: bug
status: open
priority: 1
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-08
closed: null
close_reason: null
---

Found on 2026-12-07 in the second live update (Ryan approved the run on card 889f0abf).

1. Run from an interactive shell (Homebrew Erlang 29 first on PATH; the board runs asdf Erlang 27 from ~/.config/foreman/board.sh), the script merged origin/main and then failed at: mix ecto.migrations --no-compile: Could not load Foreman.Repo, error: :nofile (after waiting for the build lock held by the live board). It stopped with the live checkout merged, one migration pending and no restart. The board reloaded the new code and showed the pending-migration error page for about 1 min, until the migration was run from a worktree and the board was restarted. Ryan saw it as a crash. A second run with the PATH of board.sh passed every step.

2. The cli step builds with MIX_ENV=prod. That escript raises at start: environment variable DATABASE_URL is missing (config/runtime.exs prod block; then SECRET_KEY_BASE). This is ticket fm-dva. The script installed it over ~/.local/bin/foreman with no backup, so every foreman call on the machine crashed from 19:43 to about 19:46, until a MIX_ENV=dev escript built at the same commit (3deef75) was installed by hand. The broken file is kept at ~/dev/foreman-worktrees/backups/foreman-cli-prod-broken-20261207.

## Acceptance
- [ ] The script uses the board toolchain itself (the PATH of board.sh), or refuses before the merge when mix resolves to another Erlang/OTP.
- [ ] A failed migration step cannot leave the live board on merged code with a pending migration (migrate from a scratch worktree before the merge, or undo the merge).
- [ ] The cli step installs a CLI that starts with no DATABASE_URL and no SECRET_KEY_BASE, runs it (foreman help, and one read against the board) before it replaces the old file, and keeps the old file as a backup.
- [ ] fm-dva is closed with this, or fixed first.
- [ ] Tests for the three points in the script tests.

## Notes
- 2026-12-10 claude: 2026-12-10: the dev CLI installed by hand on 2026-12-07 was built with Erlang 29 and failed under asdf Erlang 27 with a nil_escript load error (seen after the restart of 2026-12-09). Rebuilt at 3deef75 under Erlang 27 with its own build path; it runs under 27 and 29; installed 2026-12-10 02:03. Old file: ~/dev/foreman-worktrees/backups/foreman-cli-otp29-20261207. The deploy script cli step must build with the oldest Erlang any session uses.
