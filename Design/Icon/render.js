// Renders each SVG given on the command line to a PNG of the same name at 1024x1024.
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  for (const svgPath of process.argv.slice(2)) {
    const svg = fs.readFileSync(svgPath, 'utf8');
    const transparent = svg.includes('data-transparent="1"');
    await page.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
    await page.screenshot({ path: svgPath.replace(/\.svg$/, '.png'), omitBackground: transparent, clip: { x: 0, y: 0, width: 1024, height: 1024 } });
  }
  await browser.close();
})();
