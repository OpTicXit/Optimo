#!/usr/bin/env bash
# Regenera las capturas de store/capturas con datos de ejemplo.
# Requiere Flutter, Python 3 y Node con Playwright (npm i -g playwright && npx playwright install chromium).
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web --release --no-web-resources-cdn -t tools/main_capturas.dart -o build/capturas
python3 -m http.server 8765 -d build/capturas >/dev/null 2>&1 &
SERVIDOR=$!
trap 'kill $SERVIDOR' EXIT
sleep 1
node tools/capturar.js http://localhost:8765 store/capturas \
  "01-panel|tab=0|2.5" "02-limpiar|tab=1|2.5" "03-archivos-grandes|ruta=grandes|2.5" \
  "04-duplicadas|ruta=duplicados|2.5" "05-uso-de-apps|tab=2|2.5" "06-historial|tab=3|2.5" \
  "07-categorias|ruta=categorias|2.5" "08-modo-oscuro|tab=0&acento=rosa|2.5" "09-revision|ruta=revision|2.5" "10-mantenimiento|ruta=mantenimiento|2.5" "11-mantenimiento-oscuro|ruta=mantenimiento&acento=azul|2.5" "12-perfiles|ruta=sistema|2.5" "13-soporte|ruta=soporte&acento=rosa|2.5" "14-asistente|ruta=asistente&guiado=1|2.5" "15-opciones-desarrollador|ruta=desarrollador|2.5" "16-bateria|ruta=bateria|2.5" "17-pantalla|ruta=pantalla&acento=azul|2.5" "18-rendimiento|ruta=rendimiento|2.5" "19-benchmark|ruta=benchmark&acento=morado|2.5" "20-debloat|ruta=debloat|2.5" "21-juegos|ruta=juegos&acento=morado|2.5" "22-whatsapp|ruta=whatsapp|2.5" "23-historial-bateria|ruta=historial-bateria&acento=azul|2.5"
