# web: el sitio de frecu.app

Página pública de Frecu (landing, `/unirse`, política de privacidad y 404) con el sistema de diseño Portadora. Es un Worker de Cloudflare de solo assets, `frecu-web`, que sirve `public/` en el dominio `frecu.app`. No usa servicios de terceros: fuentes, scripts y estilos salen del propio sitio.

- `public/`: lo que se publica. `vendor/` son copias del prototipo de `docs/diseno/`; `fonts/` lleva cada fuente con su licencia OFL.
- `public/_headers`: CSP, cabeceras de seguridad y caché (fuentes un año e inmutables; HTML, CSS y JS 5 minutos).
- `wrangler.jsonc`: nombre, carpeta de assets, página 404 y dominio personalizado.

Los comandos se ejecutan dentro de `web/`, con wrangler 4.160.0 (la versión de `cloud/`).

## Previsualizar

```sh
npx wrangler@4.160.0 dev
```

Sirve el sitio en local aplicando `_headers` y la página 404, igual que en Cloudflare.

## Intro de arranque

La landing (`index.html`, con `data-intro` en `<html>`) abre con la intro de la app acortada a unos 3 s: la portadora se pliega en la marca (`drawSplash` del motor) y aparece «Frecu» con «Voz de grupo. Sin internet.», siempre de noche. `tema.js` la decide antes del primer pintado (una vez por pestaña con `sessionStorage`, nunca con `prefers-reduced-motion`) y `landing.js` crea la capa; se salta con un clic, una tecla, la rueda o al deslizar. Sin JavaScript no aparece y el contenido sigue en el HTML.

## Unirse desde el navegador

`public/unirse.html` (`/unirse`) recibe el enlace de una invitación (`https://<host>/j/<id>#c=<código>&…`), lo valida en el navegador con `public/unirse.js` y lleva al invitado web en `UNIRSE_BASE` (`https://unirse.frecu.app`), con el fragmento tal cual: el código no se manda a ningún servidor. La validación es la función pura `leerInvitacion`, probada sin dependencias:

```sh
node --test test/*.test.mjs
```

## Regenerar la política de privacidad

`public/privacidad.html` se genera desde `docs/privacidad.md`; no lo edites a mano.

```sh
python3 generar_privacidad.py
```

## SEO y métricas

- `public/index.html` lleva canonical, Open Graph, Twitter y datos estructurados JSON-LD (`<script type="application/ld+json">`, el único `<script>` sin `src` permitido: no se ejecuta). `public/robots.txt` y `public/sitemap.xml` anuncian `/`, `/privacidad` y `/unirse`; actualiza su `lastmod` al cambiar una página.
- Métricas: solo las analíticas que Cloudflare da del lado del servidor. El sitio no lleva scripts de analítica, cookies ni servicios externos, y la CSP no se toca por esto.

## Regenerar la imagen para compartir

`public/og.png` (1200 × 630) sale de la plantilla `og/og.html`, que usa las fuentes, los estilos y el motor del sitio; `public/apple-touch-icon.png` (180 × 180), de `docs/marca/frecu-icono-512.png`. Necesita macOS con Google Chrome:

```sh
python3 generar_og.py              # reescribe las dos imágenes
python3 generar_og.py --comprobar  # solo revisa que existan y su tamaño
```

Revisa el PNG a ojo después de regenerarlo: la captura no se compara byte a byte.

## Verificar

```sh
bash verificar.sh            # archivos, rutas, fuentes, scripts en línea, páginas, SEO, marca, /unirse (node --test) y despliegue
bash verificar.sh --deploy   # además, wrangler deploy --dry-run
```

## Desplegar

Con la sesión de Cloudflare abierta (`npx wrangler@4.160.0 login`) en la cuenta donde está el dominio `frecu.app`:

```sh
bash verificar.sh --deploy && npx wrangler@4.160.0 deploy
```

Las fuentes se guardan en caché un año como inmutables: si cambias un `.woff2`, cámbiale también el nombre (y su ruta en `public/fuentes.css`).
