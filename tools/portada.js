// Renderiza tools/portada.html a store/graficos/portada.png (uso: node tools/portada.js).
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1600, height: 900 }, deviceScaleFactor: 1 });
  await p.goto('file://' + path.resolve(__dirname, 'portada.html'));
  await p.waitForTimeout(500);
  await p.screenshot({ path: path.resolve(__dirname, '../store/graficos/portada.png') });
  await b.close();
})();
