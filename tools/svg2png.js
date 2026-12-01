// uso: node svg2png.js entrada.svg salida.png ancho alto
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const [,, inp, out, w, h] = process.argv;
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: +w, height: +h } });
  const svg = fs.readFileSync(inp, 'utf8');
  await p.setContent(`<html><body style="margin:0;background:transparent">${svg.replace('<svg ', `<svg style="display:block;width:${w}px;height:${h}px" `)}</body></html>`);
  await p.waitForTimeout(300);
  await p.screenshot({ path: out, omitBackground: true, clip: { x: 0, y: 0, width: +w, height: +h } });
  await b.close();
})();
