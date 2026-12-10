# Mermaid upgrade

Ready for coordinator review with the approved corpus exception. No commits, pushes, ticket edits or live-board changes.

## Changed

- `assets/vendor/mermaid.min.js` now contains Mermaid 12.4.1. The upstream file is unchanged except for its final ES module export. `assets/vendor/mermaid.README.md` records the approved URL, 5,757,583-byte size and SHA256.
- `assets/js/mermaid.js` uses the base theme and reads the board's font and color tokens when each queued draw starts. A canvas converts OKLCH colors to sRGB and composites the translucent dark border. Theme changes redraw the diagrams.
- The strict security settings, HTML-label ban, DOMPurify forbid list, queue, teardown checks and source fallback remain. The secure list now also protects `themeVariables`. Theme initialization errors use the existing fallback.
- Added the exact incident source and other diagram types in `test/fixtures/mermaid/diagrams.txt`, a Markdown preservation test, `tools/mermaid-acceptance.cjs`, and a database-guarded preview seed in `tools/mermaid-preview.exs`.

No ELK add-on or npm dependency was added. The minified app bundle grows from 2,953,182 to 6,147,682 bytes. Gzip grows from 860,493 to 1,775,530 bytes, an increase of 915,037 bytes. See [page-weight.json](evidence/page-weight.json).

## Evidence

### Rendering and safety

The exact incident ER diagram hangs on 11.4.1 for more than five seconds. It renders on 12.4.1 in 145 ms in the final checker run. A simpler tilde comment did not reproduce the bug, so the fixture retains the exact incident source.

- [Base hang](evidence/base-tilde.log) and [failing browser regression](evidence/red-browser.log).
- [Final browser regression](evidence/final-browser.log) passes at 1440x900, 820x1180 and 390x844 in both themes. It checks four drawings, the syntax-error message and source, theme redraw, local horizontal scrolling and no console or page errors.
- [Security probe](evidence/security-check.log) confirms an init directive cannot enable HTML, images or script links, or replace the board theme. A valid diagram after a syntax error still renders.
- [Full corpus checker](evidence/after-checker.log) reports `128 blocks, 3 bad. Mermaid 12.4.1`. All calls settle. The three syntax errors also fail on 11.4.1, as shown in [the base comparison](evidence/base-invalid-docs.log).

Ryan approved keeping these errors out of scope in decision `1c766727-80fd-4952-b2aa-a2f049e2c030`, answered "Keep existing errors out of scope":

- `docs/machines/notification_permission.md:5`
- `docs/specs/session-recovery.design.md:169`
- `docs/specs/sessions-navigation.design.md:81`

The protected document folders are unchanged. The upgrade resolves every hang in the test set. No worker, iframe or Promise timeout was added. This fixes the reported hang but does not guarantee that every possible future Mermaid input is safe from a synchronous parser or layout hang.

### Screenshots

[All 36 screenshots](evidence/screenshots.md) cover Documents, the stage machine and the epic design pack at all three sizes in both themes. I inspected every image in the [before contact sheet](evidence/base-contact.png) and [after contact sheet](evidence/after-contact.png), plus the recording frames.

Before images omit the tilde from the incident comment so the base can draw. The exact failing source has separate timeout evidence. After images include the tilde. The new state arrows use right angles with rounded corners, and the diagrams stay within their horizontal scroll boxes.

The captures have no console, page, network or LiveView errors. Strict contrast checks pass in dark mode. Light-mode checks flag existing sidebar and epic labels at 4.39:1, outside the diagrams. The same labels appear in the base warnings. See the logs and result files under `evidence/before/` and `evidence/after/`.

### Tests and build

Tests ran in this worktree with OTP 27, `MIX_TEST_PARTITION=mermaid-upgrade`, `TMPDIR=/private/tmp/mermaid-upgrade/`, `FOREMAN_URL=http://127.0.0.1:9`, no Pi shim path, and `--max-cases 4`.

- Base: 2694 tests, 27 failures. Final recheck: 2695 tests, the same 27 failures. `comm` in both directions is empty. See [base names](evidence/base-failures.txt), [final names](evidence/final-recheck-failures.txt), and [final suite output](evidence/final-recheck-tests.log).
- One intervening full run had an additional database-ownership failure in `LockedReplyTest`. Its isolated rerun passed both tests, and the next full run returned to the exact baseline list.
- CoordinatorIntegrationTest, PaneEnvironmentTest and CLITransportTest pass when run separately.
- The focused Markdown and Documents tests pass, 13 tests. Python script tests pass, 32 tests.
- Compilation with warnings as errors and formatting checks for changed Elixir files pass. The app bundle builds.
- `mix precommit --max-cases 4` stops at a baseline hygiene error in unchanged `tickets/fm-4sj.md`. The remaining checks ran separately. I did not edit the ticket to bypass the check.
- The upstream library emits an esbuild negative-zero comparison warning and contains trailing whitespace. Both remain to preserve upstream bytes. Hand-written diffs pass `git diff --check`.
- CSS-token verification checked 264 tokens and skipped 76 dynamic tokens. Every finding is inside the vendor file, where the scanner treats Mermaid classes, optional CSS variables and property strings as application Tailwind tokens. No application-token finding was reported.

Firefox was not verified. Its Playwright binary is absent, and the brief permits no further downloads. All browser evidence uses headless Chromium.

## Try it

Preview: http://127.0.0.1:4838/documents/diagrams?path=docs%2Fdiagrams.md

Epic: http://127.0.0.1:4838/epics/diagrams/draft:mermaid

Stage: http://127.0.0.1:4838/documents/foreman?path=docs%2Fmachines%2Fstage.md

The preview remains running against `foreman_mermaid_preview`, with role `web`. Its config is `/private/tmp/mermaid-upgrade/config/foreman.toml`. Both tmux socket settings use `mermaid-upgrade-scratch`. Stub `claude` and `pi` commands precede the regular PATH. No real board requests are seeded.

| Process | PID | Start time, Mac local time |
| --- | --- | --- |
| Phoenix BEAM | 46530 | 2026-12-10 16:33:00 |
| esbuild watcher | 46675 | 2026-12-10 16:33:02 |
| Tailwind watcher | 46676 | 2026-12-10 16:33:02 |
| Scratch tmux server | 86472 | 2026-12-10 17:11:30 |

The full Phoenix process tree is in [preview-processes.txt](evidence/preview-processes.txt).

From this worktree, reseed or rerun the browser check with:

```sh
source /private/tmp/mermaid-upgrade/env
mix run tools/mermaid-preview.exs
node tools/mermaid-acceptance.cjs
```

Walkthrough: `/Users/ryanmessner/dev/foreman/builds/fm-ys4/walkthrough.json`

The seven-step headless recording passes. [Video](evidence/page@fb6a560ea47cb7bf2d03186a1639093e.webm), [record output](evidence/walkthrough.log), and [last frame](evidence/walkthrough-last.png). An initial recording failed on a non-unique check selector. The selector was narrowed and the recording rerun successfully.

## Review

I reviewed the working diff against `3deef75adf2c1ebd2e5cd3f33007a290d4c56614`, one axis at a time, without subagents.

### Standards

No open Critical or Important findings. No new stateful workflow, package setup or inline script. The theme conversion is an adapter. The preview seed refuses the live database. Upstream internals were outside this standards review. [Full findings](evidence/review-standards.md).

### Spec

No open Critical or Important findings under the approved corpus exception. Fixed the first export adaptation, which incorrectly used a script-global property inside the ES module. Also moved theme initialization into the error fallback boundary. Declined to claim universal hang prevention. [Full findings](evidence/review-spec.md).

### Risk

No open Critical or Important findings. The actual-page regression and security probe reach proof level 5. They exercise the shipped bundle, incident source, theme switch, sanitization and error recovery. Remaining risks are the larger bundle, absent Firefox evidence and future unknown upstream hangs. This was not a comprehensive upstream security audit. [Full findings](evidence/review-risk.md).

## Final gate output

```text
PASS: 2695 tests, 27 baseline failures; comm in both directions is empty.
PASS: six browser cells; fallback, theme switch, local scrolling; no browser errors.
PASS: 125 corpus drawings, 3 approved baseline syntax errors, zero hangs.
PASS: incident ER renders in 145 ms.
PASS: compile, changed-file format checks, security probe and walkthrough.
BASELINE BLOCKER: precommit hygiene error in unchanged tickets/fm-4sj.md.
NOTICES: upstream warning/whitespace, vendor-only CSS lint findings,
         existing light-theme label contrast, Firefox not installed.
```
