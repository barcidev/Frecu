#!/usr/bin/env bash
# Comprobaciones del sitio de frecu.app (web/public). Sale con 1 si algo falla.
# Uso, desde la raíz del repositorio o desde web/:  bash web/verificar.sh [--deploy]
#   --deploy  corre además `wrangler deploy --dry-run` (necesita red para npx).
# Cada corte de la épica añade aquí sus comprobaciones.
set -u
deploy=0
for arg in "$@"; do
  case "$arg" in
    --deploy) deploy=1 ;;
    *) echo "opción desconocida: $arg (uso: bash web/verificar.sh [--deploy])"; exit 2 ;;
  esac
done
cd "$(dirname "$0")" || exit 1
PUB=public
fallos=0
ok() { printf '  ok  %s\n' "$1"; }
mal() { printf '  MAL %s\n' "$1"; fallos=$((fallos + 1)); }

echo "Archivos"
for f in index.html landing.css landing.js tema.js favicon.svg unirse.html unirse.js escaner.js \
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
# Solo se admiten datos JSON-LD (type="application/ld+json"), que no se ejecutan.
en_linea=$(grep -Hn '<script' "$PUB"/*.html 2>/dev/null | grep -v 'src=' | grep -vF '<script type="application/ld+json">' || true)
if [ -n "$en_linea" ]; then mal "scripts en línea:"; echo "$en_linea"; else ok "ningún <script> sin src (salvo JSON-LD)"; fi
manejadores=$(grep -HnE '\son[a-z]+="' "$PUB"/*.html 2>/dev/null || true)
if [ -n "$manejadores" ]; then mal "manejadores en línea (onclick=…):"; echo "$manejadores"; else ok "ningún manejador en línea"; fi

echo "Páginas"
for f in privacidad.html terminos.html 404.html; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
  if [ -f "$PUB/$f" ] && grep -n '<script' "$PUB/$f" | grep -v 'src=' | grep -qvF '<script type="application/ld+json">'; then mal "$f tiene un <script> sin src"; fi
done
# No se publica una página con datos sin llenar (marcadores entre corchetes de docs/privacidad.md).
sin_llenar=$(grep -lF -e 'class="todo"' -e '[correo de contacto]' "$PUB"/*.html 2>/dev/null || true)
if [ -n "$sin_llenar" ]; then
  mal "datos sin llenar (class=\"todo\" o [correo de contacto]) en: $(echo "$sin_llenar" | tr '\n' ' ')"
else
  ok "ningún html con datos sin llenar"
fi
# La privacidad registrada debe ser lo que genera docs/privacidad.md (no la reescribe).
if python3 generar_privacidad.py --comprobar >/dev/null 2>&1; then
  ok "privacidad.html y terminos.html al día con docs/privacidad.md y docs/terminos.md"
else
  mal "privacidad.html o terminos.html no están al día: python3 web/generar_privacidad.py"
fi
# Términos propios (Android los enlaza desde Frecu Pro): canonical, en el sitemap y enlazados en los pies.
if grep -qF '<link rel="canonical" href="https://frecu.app/terminos">' "$PUB/terminos.html" 2>/dev/null; then ok "terminos.html: canonical"; else mal "terminos.html sin canonical https://frecu.app/terminos"; fi
if grep -qF '<loc>https://frecu.app/terminos</loc>' "$PUB/sitemap.xml" 2>/dev/null; then ok "sitemap.xml anuncia /terminos"; else mal "sitemap.xml sin /terminos"; fi
for f in index.html unirse.html privacidad.html; do
  if grep -qE 'href="/?terminos(\.html)?"' "$PUB/$f" 2>/dev/null; then ok "$f enlaza los términos"; else mal "$f no enlaza /terminos"; fi
done
# Declaraciones obligatorias de privacidad v1.0 (STORE-001) y copy sin Frecu Pro / registro.
for patron in 'mediaProjection' 'AudioPlaybackCapture' 'Google ML Kit' 'mobile_scanner' 'Firebase Crashlytics' 'localStorage'; do
  if grep -qF "$patron" "$PUB/privacidad.html" 2>/dev/null; then
    ok "privacidad.html declara $patron"
  else
    mal "privacidad.html no declara $patron"
  fi
done
if grep -qiE 'frecu pro|requiere registro' "$PUB/index.html" "$PUB/landing.js" 2>/dev/null; then
  mal "index.html o landing.js todavía mencionan Frecu Pro o registro"
else
  ok "landing alineada con v1.0 (sin Frecu Pro ni registro)"
fi

echo "SEO"
# Imagen para compartir, ícono de iPhone, robots y sitemap (python3 web/generar_og.py).
for f in og.png apple-touch-icon.png robots.txt sitemap.xml; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
done
if python3 generar_og.py --comprobar >/dev/null 2>&1; then
  ok "og.png de 1200 × 630 y apple-touch-icon.png de 180 × 180"
else
  mal "og.png o apple-touch-icon.png sin su tamaño: python3 web/generar_og.py"
fi
for patron in '<link rel="canonical" href="https://frecu.app/">' \
  '<meta property="og:image" content="https://frecu.app/og.png">' \
  '<meta name="twitter:card" content="summary_large_image">'; do
  if grep -qF "$patron" "$PUB/index.html" 2>/dev/null; then ok "index.html: $patron"; else mal "index.html sin $patron"; fi
done
if grep -qF 'Sitemap: https://frecu.app/sitemap.xml' "$PUB/robots.txt" 2>/dev/null; then
  ok "robots.txt apunta al sitemap"
else
  mal "robots.txt sin Sitemap: https://frecu.app/sitemap.xml"
fi
# app-ads.txt autoriza a AdMob a vender los anuncios de Frecu (editor de la cuenta de AdMob).
if grep -qxF 'google.com, pub-1509452689868973, DIRECT, f08c47fec0942fa0' "$PUB/app-ads.txt" 2>/dev/null; then
  ok "app-ads.txt con el editor de AdMob"
else
  mal "app-ads.txt sin google.com, pub-1509452689868973, DIRECT, f08c47fec0942fa0"
fi
# El JSON-LD de index.html debe ser JSON válido (un error lo hace invisible para los buscadores).
if jsonld=$(python3 - "$PUB/index.html" 2>&1 <<'PY'
import json, re, sys
bloques = re.findall(r'<script type="application/ld\+json">(.*?)</script>', open(sys.argv[1], encoding='utf-8').read(), re.S)
if not bloques:
    sys.exit('index.html no tiene JSON-LD')
tipos = []
for b in bloques:
    datos = json.loads(b)
    for d in datos.get('@graph', [datos]) if isinstance(datos, dict) else datos:
        tipos.append(d.get('@type'))
print(', '.join(map(str, tipos)))
PY
); then ok "JSON-LD válido: $jsonld"; else mal "JSON-LD: $(echo "$jsonld" | tail -1)"; fi

echo "Marca"
# La palabra de marca junto al logo va con mayúscula: «Frecu».
minuscula=$(grep -Hn '<b>frecu</b>' "$PUB"/*.html og/og.html generar_privacidad.py 2>/dev/null || true)
if [ -n "$minuscula" ]; then mal "marca en minúscula (<b>frecu</b>):"; echo "$minuscula"; else ok "la marca dice <b>Frecu</b>"; fi
# Frecu es un producto de Palyris: el pie de cada página lo enlaza (privacidad.html, desde generar_privacidad.py).
for f in index.html unirse.html 404.html privacidad.html terminos.html; do
  if python3 - "$PUB/$f" <<'PY3'
import re, sys
pies = re.findall(r'<footer class="lp-foot">(.*?)</footer>', open(sys.argv[1], encoding='utf-8').read(), re.S)
linea = 'Hecho en Colombia&nbsp;· Un producto de <a href="https://palyris.com/">Palyris</a>&nbsp;· ©&nbsp;2026&nbsp;Frecu'
sys.exit(0 if len(pies) == 1 and linea in pies[0] else 1)
PY3
  then ok "$f: el pie enlaza Palyris"; else mal "$f: el pie no dice «Un producto de Palyris» con enlace a https://palyris.com/"; fi
done
# En el JSON-LD, Palyris publica la app y el sitio; el autor sigue siendo la persona.
if editor=$(python3 - "$PUB/index.html" 2>&1 <<'PY4'
import json, re, sys
bloques = re.findall(r'<script type="application/ld\+json">(.*?)</script>', open(sys.argv[1], encoding='utf-8').read(), re.S)
grafo = [d for b in bloques for d in json.loads(b).get('@graph', [])]
palyris = {'@id': 'https://palyris.com/#empresa', '@type': 'Organization', 'name': 'Palyris', 'url': 'https://palyris.com/'}
for tipo in ('MobileApplication', 'WebSite'):
    d = next((d for d in grafo if d.get('@type') == tipo), None)
    if d is None or d.get('publisher') != palyris:
        sys.exit(f'{tipo} sin publisher Palyris (Organization, https://palyris.com/)')
app = next(d for d in grafo if d.get('@type') == 'MobileApplication')
if app.get('author', {}).get('@type') != 'Person':
    sys.exit('el author de MobileApplication debe seguir siendo una Person')
print('MobileApplication y WebSite publicados por Palyris')
PY4
); then ok "JSON-LD: $editor"; else mal "JSON-LD: $(echo "$editor" | tail -1)"; fi

echo "Unirse"
# /unirse: canonical, en el sitemap, enlazada desde la landing y su validación probada con node --test.
if grep -qF '<link rel="canonical" href="https://frecu.app/unirse">' "$PUB/unirse.html" 2>/dev/null; then ok "unirse.html: canonical"; else mal "unirse.html sin canonical https://frecu.app/unirse"; fi
if grep -qF '<loc>https://frecu.app/unirse</loc>' "$PUB/sitemap.xml" 2>/dev/null; then ok "sitemap.xml anuncia /unirse"; else mal "sitemap.xml sin /unirse"; fi
n=$(grep -c 'href="/unirse"' "$PUB/index.html" 2>/dev/null || true)
if [ "${n:-0}" -ge 2 ]; then ok "index.html enlaza /unirse en la barra y en el héroe"; else mal "index.html debe enlazar /unirse en la barra y en el héroe"; fi
if command -v node >/dev/null 2>&1; then
  if salida=$(node --test test/*.test.mjs 2>&1); then
    ok "node --test test/ ($(echo "$salida" | grep -E '^ℹ pass' | sed 's/ℹ //'))"
  else
    mal "node --test test/ falló:"; echo "$salida" | tail -30
  fi
else
  mal "falta node para correr test/*.test.mjs"
fi

echo "Escáner QR"
# /unirse lee el QR con BarcodeDetector o, si no hay, con jsQR (Apache-2.0) servido desde vendor-qr/.
for f in vendor-qr/jsQR.js vendor-qr/LICENSE; do
  if [ -f "$PUB/$f" ]; then ok "$f"; else mal "falta $f"; fi
done
if grep -q 'Apache License' "$PUB/vendor-qr/LICENSE" 2>/dev/null; then ok "vendor-qr/LICENSE es la Apache-2.0"; else mal "vendor-qr/LICENSE no es la Apache-2.0 de jsQR"; fi
# La cámara: negada en todo el sitio (/*) y permitida al propio sitio solo en /unirse y /unirse.html, quitando antes la heredada.
if camara=$(python3 - "$PUB/_headers" 2>&1 <<'PY2'
import re, sys
reglas, ruta = {}, None
for linea in open(sys.argv[1], encoding='utf-8'):
    if not linea.strip() or linea.lstrip().startswith('#'):
        continue
    if not linea[0].isspace():
        ruta = linea.strip(); reglas[ruta] = []
    elif ruta:
        reglas[ruta].append(linea.strip())
def politica(ruta):
    return [l for l in reglas.get(ruta, []) if l.startswith('Permissions-Policy:')]
todas = politica('/*')
if len(todas) != 1 or 'camera=()' not in todas[0]:
    sys.exit('/* debe negar la cámara con camera=()')
permitidas = ('/unirse', '/unirse.html')
for r in permitidas:
    pol = politica(r)
    if '! Permissions-Policy' not in reglas.get(r, []) or len(pol) != 1 or 'camera=(self)' not in pol[0]:
        sys.exit(f'{r} debe quitar la Permissions-Policy heredada y ponerla con camera=(self)')
otras = [r for r in reglas if r not in permitidas and any('camera=(self)' in l for l in politica(r))]
if otras:
    sys.exit('la cámara solo se permite en /unirse y /unirse.html, no en: ' + ' '.join(otras))
if not any(l.startswith('Cache-Control:') for l in reglas.get('/vendor-qr/*', [])):
    sys.exit('/vendor-qr/* sin su Cache-Control')
print('cámara solo en /unirse y /unirse.html (camera=(self)); /vendor-qr/* con caché')
PY2
); then ok "_headers: $camara"; else mal "_headers: $(echo "$camara" | tail -1)"; fi

echo "Memoria STATES"
if command -v node >/dev/null 2>&1; then
  if mem=$(node - "$PUB/vendor/components.js" 2>&1 <<'JS'
const fs = require('node:fs');
const vm = require('node:vm');
const code = fs.readFileSync(process.argv[2], 'utf8');
const ctx = {
  document: { addEventListener() {}, querySelectorAll() { return []; } },
  Theme: { c: () => '#fff' },
  Loop: { t: 0 },
  animate() {},
  surface() { return null; },
  requestAnimationFrame() {},
};
vm.createContext(ctx);
vm.runInContext(code + '\nthis.__api = { STATES, st, releaseState, releaseStates, hydrate };', ctx);
const { STATES, st, releaseState, releaseStates, hydrate } = ctx.__api;
for (let i = 0; i < 10; i++) {
  const mesh = { i };
  const ptt = { i };
  const id1 = st(mesh);
  const id2 = st(ptt);
  const cvs = [
    { dataset: { c: 'mesh', st: id1 }, __hyd: false },
    { dataset: { c: 'ptt', st: id2 }, __hyd: false },
  ];
  const root = { querySelectorAll(sel) { return sel === '.seg' ? [] : cvs; } };
  hydrate(root);
  if (cvs[0].__st !== mesh || cvs[1].__st !== ptt) throw new Error('hydrate no asignó __st');
  releaseStates(root);
}
const manualId = st({ unhydrated: true });
if (STATES.size !== 1) throw new Error('st no registró el estado');
releaseState(manualId);
if (STATES.size !== 0) throw new Error(`STATES retuvo ${STATES.size} entradas`);
console.log('STATES.size === 0 tras 10 ciclos y releaseState');
JS
  ); then ok "components.js: $mem"; else mal "components.js: $(echo "$mem" | tail -1)"; fi
fi

echo "Despliegue"
# AC5 y AC6: Worker de solo assets frecu-web en frecu.app, con CSP, HSTS, staging y caché en _headers.
for f in wrangler.jsonc "$PUB/_headers"; do
  if [ -f "$f" ]; then ok "$f"; else mal "falta $f"; fi
done
if [ -f wrangler.jsonc ]; then
  for patron in '"name": "frecu-web"' '"workers_dev": false' '"preview_urls": false' \
    '"directory": "./public"' '"not_found_handling": "404-page"' \
    '"pattern": "frecu.app"' '"pattern": "staging.frecu.app"' '"custom_domain": true'; do
    if grep -qF "$patron" wrangler.jsonc; then ok "wrangler.jsonc: $patron"; else mal "wrangler.jsonc sin $patron"; fi
  done
  if grep -q '"account_id"' wrangler.jsonc; then mal "wrangler.jsonc no debe llevar account_id"; fi
fi
if [ -f "$PUB/_headers" ]; then
  for patron in "script-src 'self';" "font-src 'self';" "connect-src 'self';" "frame-ancestors 'none'" \
    'Strict-Transport-Security: max-age=31536000; includeSubDomains' \
    'X-Content-Type-Options: nosniff' 'Referrer-Policy:' 'Permissions-Policy:' 'X-Frame-Options: DENY' \
    '/fonts/*' 'immutable'; do
    if grep -qF "$patron" "$PUB/_headers"; then ok "_headers: $patron"; else mal "_headers sin $patron"; fi
  done
  if grep -E '^[[:space:]]*Content-Security-Policy:' "$PUB/_headers" | grep -qE "script-src[^;]*'unsafe-inline'"; then
    mal "_headers: script-src no debe permitir 'unsafe-inline'"
  fi
fi
if [ "$deploy" -eq 1 ]; then
  # WRANGLER permite usar otro binario (p. ej. el de cloud/node_modules/.bin/wrangler).
  wrangler_cmd=${WRANGLER:-npx -y wrangler@4.160.0}
  if salida=$($wrangler_cmd deploy --dry-run 2>&1); then
    ok "wrangler deploy --dry-run"
  else
    mal "wrangler deploy --dry-run falló:"; echo "$salida" | tail -20
  fi
else
  echo "  --  dry-run de wrangler omitido (usa --deploy)"
fi

echo
if [ "$fallos" -gt 0 ]; then echo "$fallos comprobaciones fallaron"; exit 1; fi
echo "Todo en orden"
