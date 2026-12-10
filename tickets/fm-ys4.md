---
id: fm-ys4
title: "A Mermaid block can freeze the browser tab that shows a document"
type: bug
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-12-10
closed: null
close_reason: null
---

Found 2026-12-10. The document drawer on a Needs you card drew docs/specs/open-factory-spec.design.md and Firefox showed This page is slowing down Firefox; the tab did not recover. Cause: an erDiagram attribute comment that holds a tilde makes mermaid.render in the vendored Mermaid 11.4.1 (assets/vendor/mermaid.min.js) never return. It runs on the main thread, so the page hangs. A parse error is handled well (Cannot draw diagram); a hang is not.

Reproduce: node ~/dev/utils/skills/skills/design-pack/scripts/check-mermaid.cjs on a file with an erDiagram whose attribute comment has a tilde. Mermaid CLI 12.2.0 draws the same block, so a newer Mermaid may fix it.

Ideas, not decided: update the vendored Mermaid (needs Ryan's approval for the download, as before); draw each block only after a click when a document has many; refuse known bad input before render. The author-side check now exists in the design-pack skill.
