---
id: fm-ys4
title: "A Mermaid block can freeze the browser tab that shows a document"
type: bug
status: closed
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-10
closed: 2026-12-10
close_reason: "Merged as c2afe4b (pull request 83). Full suite equal to baseline; Ryan answered Works on the try-it card af0aa2b1."
---

Found 2026-12-10. The document drawer on a Needs you card drew docs/specs/open-factory-spec.design.md and Firefox showed This page is slowing down Firefox; the tab did not recover. Cause: an erDiagram attribute comment that holds a tilde makes mermaid.render in the vendored Mermaid 11.4.1 (assets/vendor/mermaid.min.js) never return. It runs on the main thread, so the page hangs. A parse error is handled well (Cannot draw diagram); a hang is not.

Reproduce: node ~/dev/utils/skills/skills/design-pack/scripts/check-mermaid.cjs on a file with an erDiagram whose attribute comment has a tilde. Mermaid CLI 12.2.0 draws the same block, so a newer Mermaid may fix it.

Ideas, not decided: update the vendored Mermaid (needs Ryan's approval for the download, as before); draw each block only after a click when a document has many; refuse known bad input before render. The author-side check now exists in the design-pack skill.

## Notes
- 2026-12-10 claude: Decision (Ryan, chat, 2026-12-10): upgrade whatever is needed so diagrams draw better. Coordinator trial in a headless browser: Mermaid 12.4.1 draws the tilde data diagram in about 130 ms and routes arrows at right angles with rounded corners by default; the ELK add-on gave no visible gain. Plan: vendor 12.4.1, board-matched base theme, no ELK. Build: mermaid-upgrade.
