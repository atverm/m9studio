// icon.mjs SVG OUTDIR renders M9 Studio's icon, an SVG, into PNGs of the
// sizes the systems ask for, in Chromium (PLAYWRIGHT names the playwright
// module), with a transparent background: OUTDIR/icon-N.png for each N.
// tools/icon.sh makes the ICO and ICNS files from them.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const [svgPath, outDir] = process.argv.slice(2);
if (!svgPath || !outDir) { console.error('usage: icon.mjs SVG OUTDIR'); process.exit(2); }
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright');
const svg = readFileSync(svgPath, 'utf8');
const sizes = [16, 24, 32, 48, 64, 128, 256, 512, 1024];
if (!/width="256" height="256"/.test(svg)) { console.error('icon: the SVG does not start at 256 by 256'); process.exit(1); }

const browser = await chromium.launch();
try {
  for (const n of sizes) {
    const page = await browser.newPage({ viewport: { width: n, height: n }, deviceScaleFactor: 1 });
    const sized = svg.replace(/width="256" height="256"/, `width="${n}" height="${n}"`);
    await page.setContent(`<html><body style="margin:0;background:transparent">${sized}</body></html>`);
    await page.screenshot({ path: `${outDir}/icon-${n}.png`, omitBackground: true, clip: { x: 0, y: 0, width: n, height: n } });
    await page.close();
  }
} finally {
  await browser.close();
}
console.log(`icon: ${sizes.length} sizes in ${outDir}`);
