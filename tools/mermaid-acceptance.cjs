// Run against the isolated preview seeded with test/fixtures/mermaid/diagrams.txt.
// NODE_PATH must point at an existing Playwright install; no packages are downloaded.
const {chromium} = require('playwright');
const assert = require('node:assert/strict');
const base = process.env.MERMAID_PREVIEW_URL || 'http://127.0.0.1:4838';
const watchdog = setTimeout(() => {
  console.error('FAIL: browser did not finish; a diagram may have blocked the page');
  process.exit(1);
}, 60000);

(async () => {
  const browser = await chromium.launch({headless: true});
  try {
    for (const [width, height] of [[1440, 900], [820, 1180], [390, 844]]) {
      for (const theme of ['light', 'dark']) {
        const context = await browser.newContext({viewport: {width, height}});
        const errors = [];
        await context.addInitScript(t => localStorage.setItem('phx:theme', t), theme);
        const page = await context.newPage();
        page.on('pageerror', error => errors.push(String(error)));
        page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
        const started = Date.now();
        await page.goto(`${base}/documents/diagrams?path=docs%2Fdiagrams.md`);
        await page.locator('.fm-diagram').first().locator('svg').waitFor({timeout: 5000});
        assert.ok(Date.now() - started < 5000, 'tilde data diagram returns within five seconds');
        await page.waitForFunction(() => document.querySelectorAll('#document-content .fm-diagram svg').length === 4, null, {timeout: 5000});
        const invalid = page.locator('.fm-diagram').last();
        assert.equal(await invalid.locator('[role=status]').textContent(), 'Cannot draw diagram. Check the source.');
        assert.match(await invalid.locator('pre').textContent(), /A\[Unclosed/);
        assert.ok(await page.evaluate(() => document.scrollingElement.scrollWidth <= innerWidth), 'no body overflow');
        const diagram = page.locator('.fm-diagram').first();
        const firstSvg = await diagram.locator('svg').getAttribute('id');
        const fill = await diagram.locator('svg rect').first().evaluate(el => getComputedStyle(el).fill);
        // The old Mermaid palette is blue/purple; board surfaces are neutral.
        const channels = fill.match(/[\d.]+/g).slice(0, 3).map(Number);
        assert.ok(Math.max(...channels) - Math.min(...channels) < 15, `neutral board surface, got ${fill}`);
        await page.locator(`#theme-${theme === 'dark' ? 'light' : 'dark'}`).click();
        await page.waitForFunction(id => document.querySelector('.fm-diagram svg')?.id !== id, firstSvg);
        const switchedFill = await diagram.locator('svg rect').first().evaluate(el => getComputedStyle(el).fill);
        assert.notEqual(switchedFill, fill, 'theme switch redraws with different surface colors');
        if (width === 390) {
          const scroll = await page.locator('.fm-diagram').nth(1).evaluate(el => {
            el.scrollLeft = el.scrollWidth;
            return {offset: el.scrollLeft, width: el.clientWidth, total: el.scrollWidth};
          });
          assert.ok(scroll.total > scroll.width && scroll.offset > 0, 'wide diagram scrolls locally');
        }
        assert.deepEqual(errors, []);
        console.log(`PASS ${width}x${height} ${theme}: tilde, four diagrams, fallback, theme switch, local scrolling, no errors`);
        await context.close();
      }
    }
  } finally {
    await browser.close();
  }
})().then(() => clearTimeout(watchdog)).catch(error => {
  clearTimeout(watchdog);
  console.error(error);
  process.exit(1);
});
