// Captura pantallas de la build web de tools/main_capturas.dart de Optimo (uso: ver tools/capturas.sh).
const { chromium } = require('playwright');
(async () => {
  const [,, base, out, ...vistas] = process.argv;
  const b = await chromium.launch();
  for (const v of vistas) {
    const [nombre, query, escala] = v.split('|');
    const p = await b.newPage({ viewport: { width: 432, height: 864 }, deviceScaleFactor: Number(escala || 1) });
    await p.goto(`${base}/?${query}`);
    await p.waitForSelector('flt-glass-pane, flutter-view', { timeout: 30000 });
    await p.waitForTimeout(4500);
    await p.screenshot({ path: `${out}/${nombre}.png` });
    await p.close();
  }
  await b.close();
})();
