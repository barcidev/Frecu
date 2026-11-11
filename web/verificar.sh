#!/usr/bin/env bash
# Comprobaciones del sitio de frecu.app (web/public). Sale con 1 si algo falla.
# Uso, desde la raíz del repositorio o desde web/:  bash web/verificar.sh
# Cada corte de la épica añade aquí sus comprobaciones.
set -u
cd "$(dirname "$0")" || exit 1
PUB=public
fallos=0
ok() { printf '  ok  %s\n' "$1"; }
mal() { printf '  MAL %s\n' "$1"; fallos=$((fallos + 1)); }

echo "Archivos"
for f in index.html landing.css landing.js tema.js favicon.svg \
  vendor/base.css vendor/ui.css vendor/screens.css \
  vendor/engine.js vendor/components.js vendor/screens.js; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
done

echo "Rutas"
if grep -rq '\.\./prototipo' "$PUB"; then
  mal "hay rutas a ../prototipo: $(grep -rl '\.\./prototipo' "$PUB" | tr '\n' ' ')"
else
  ok "nada apunta a ../prototipo"
fi

echo "Fuentes"
# AC2: las fuentes salen del propio sitio (fonts/), con su licencia OFL al lado; nada de Google Fonts.
if grep -rqE 'fonts\.(googleapis|gstatic)\.com' "$PUB"; then
  mal "hay referencias a Google Fonts: $(grep -rlE 'fonts\.(googleapis|gstatic)\.com' "$PUB" | tr '\n' ' ')"
else
  ok "nada pide fonts.googleapis.com ni fonts.gstatic.com"
fi
for f in fonts/archivo/Archivo.woff2 fonts/archivo/OFL.txt \
  fonts/martianmono/MartianMono.woff2 fonts/martianmono/OFL.txt \
  fonts/doto/Doto.woff2 fonts/doto/OFL.txt; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
done
for familia in 'Archivo' 'Martian Mono' 'Doto'; do
  if grep -q "font-family: '$familia';" "$PUB/fuentes.css" 2>/dev/null; then
    ok "fuentes.css declara '$familia'"
  else
    mal "fuentes.css no declara '$familia'"
  fi
done

echo "Scripts en línea"
# Todo <script> de los html debe cargar un archivo (src=): la CSP no permite scripts en línea.
en_linea=$(grep -Hn '<script' "$PUB"/*.html 2>/dev/null | grep -v 'src=' || true)
if [ -n "$en_linea" ]; then mal "scripts en línea:"; echo "$en_linea"; else ok "ningún <script> sin src"; fi
manejadores=$(grep -HnE '\son[a-z]+="' "$PUB"/*.html 2>/dev/null || true)
if [ -n "$manejadores" ]; then mal "manejadores en línea (onclick=…):"; echo "$manejadores"; else ok "ningún manejador en línea"; fi

echo "Páginas"
for f in privacidad.html 404.html; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
  if [ -f "$PUB/$f" ] && grep -n '<script' "$PUB/$f" | grep -qv 'src='; then mal "$f tiene un <script> sin src"; fi
done
# La privacidad registrada debe ser lo que genera docs/privacidad.md (no la reescribe).
if python3 generar_privacidad.py --comprobar >/dev/null 2>&1; then
  ok "privacidad.html al día con docs/privacidad.md"
else
  mal "privacidad.html no está al día: python3 web/generar_privacidad.py"
fi

echo
if [ "$fallos" -gt 0 ]; then echo "$fallos comprobaciones fallaron"; exit 1; fi
echo "Todo en orden"
