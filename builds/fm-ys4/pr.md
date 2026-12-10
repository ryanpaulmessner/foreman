## What changes

The board draws diagrams with Mermaid 12.4.1 instead of 11.4.1, in the board's own colors.

- Arrows run at right angles with rounded corners.
- Diagram surfaces, borders, lines and text use the board theme in light and dark, and diagrams draw again when the theme changes.
- An entity diagram with a `~` in an attribute comment blocked the page on 11.4.1. It now draws.

## What stays the same

- The strict security settings, the ban on HTML labels, the sanitizer rules and the "Cannot draw diagram. Check the source." fallback.
- No new package. `assets/vendor/mermaid.min.js` is the upstream file with only its last line changed to an ES module export. The README beside it records the URL, size and SHA256.

## Cost

The app bundle grows from 0.86 MB to 1.78 MB gzipped.

## Evidence

- Full suite: 2695 tests, 27 failures, the same 27 that fail on the base commit.
- Browser check at 1440x900, 820x1180 and 390x844, light and dark: four diagrams draw, the fallback shows for bad source, the theme switch redraws, wide diagrams scroll in their own box, no console errors. Run it with `node tools/mermaid-acceptance.cjs` against a preview seeded by `tools/mermaid-preview.exs`.
- All 128 diagram blocks in the repo documents settle. Three have syntax errors that also fail on 11.4.1; they are not changed here.
- Tried in Firefox on a live preview by Ryan.

## Not covered

- Automated browser checks ran in headless Chromium only.
- A future diagram that makes Mermaid loop would still block the page. No timeout was added.
