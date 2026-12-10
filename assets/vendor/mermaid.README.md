# Mermaid

`mermaid.min.js` is Mermaid **12.4.1**, downloaded from
https://cdn.jsdelivr.net/npm/mermaid@12.4.1/dist/mermaid.min.js
(5,757,583 bytes upstream). SHA256 of the upstream file:
`9b5293fd4b93ee841010d1089147c585d2a29a7f9605070d2a0d8d3c32f90820`.
Download and upgrade approved by Ryan in chat on 2026-12-10:
"let's upgrade whatever we need to to get those to render better" (fm-ys4).

The final global assignment is replaced with an ES module default export so
esbuild can import the bundle. The rest of the upstream file is unchanged.
License notices are retained in the bundle. No CDN is used at runtime.
