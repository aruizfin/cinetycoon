// Renders every SVG in a folder to a transparent PNG (240 x 240 by default).
// Needs Node and Playwright with Chromium, and the Luckiest Guy font (free,
// Google Fonts) in art/icons/tools/fonts/ for the few icons with letters.
// Usage, from the repo root:
//   node art/icons/tools/export.js art/icons/svg /tmp/icons-png 240
const { chromium } = require('playwright');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { pathToFileURL } = require('url');

(async () => {
  const [src, dst, sizeArg] = process.argv.slice(2);
  const size = +(sizeArg || 240);
  const font = pathToFileURL(path.join(__dirname, 'fonts', 'LuckiestGuy-Regular.ttf')).href;
  const scratch = path.join(os.tmpdir(), 'icon-export.html');
  fs.mkdirSync(dst, { recursive: true });
  const names = fs.readdirSync(src).filter((f) => f.endsWith('.svg')).map((f) => f.slice(0, -4));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: size + 40, height: size + 40 }, deviceScaleFactor: 1 });
  for (const name of names) {
    const svg = fs
      .readFileSync(path.join(src, name + '.svg'), 'utf8')
      .replace('width="128" height="128"', `width="${size}" height="${size}"`);
    fs.writeFileSync(
      scratch,
      `<!doctype html><html><head><style>
@font-face { font-family: "Luckiest Guy"; src: url(${font}); }
html, body { margin: 0; background: transparent; }
#box { width: ${size}px; height: ${size}px; }
#box svg { display: block; }
</style></head><body><div id="box">${svg}</div></body></html>`,
    );
    await page.goto(pathToFileURL(scratch).href);
    await page.evaluate(() => document.fonts.ready);
    await page.locator('#box').screenshot({ path: path.join(dst, name + '.png'), omitBackground: true });
  }
  await browser.close();
  console.log(`${names.length} exported`);
})();
