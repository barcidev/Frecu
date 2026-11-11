# web: el sitio de frecu.app

Página pública de Frecu (landing, política de privacidad y 404) con el sistema de diseño Portadora. Es un Worker de Cloudflare de solo assets, `frecu-web`, que sirve `public/` en el dominio `frecu.app`. No usa servicios de terceros: fuentes, scripts y estilos salen del propio sitio.

- `public/`: lo que se publica. `vendor/` son copias del prototipo de `docs/diseno/`; `fonts/` lleva cada fuente con su licencia OFL.
- `public/_headers`: CSP, cabeceras de seguridad y caché (fuentes un año e inmutables; HTML, CSS y JS 5 minutos).
- `wrangler.jsonc`: nombre, carpeta de assets, página 404 y dominio personalizado.

Los comandos se ejecutan dentro de `web/`, con wrangler 4.160.0 (la versión de `cloud/`).

## Previsualizar

```sh
npx wrangler@4.160.0 dev
```

Sirve el sitio en local aplicando `_headers` y la página 404, igual que en Cloudflare.

## Regenerar la política de privacidad

`public/privacidad.html` se genera desde `docs/privacidad.md`; no lo edites a mano.

```sh
python3 generar_privacidad.py
```

## Verificar

```sh
bash verificar.sh            # archivos, rutas, fuentes, scripts en línea, páginas y despliegue
bash verificar.sh --deploy   # además, wrangler deploy --dry-run
```

## Desplegar

Con la sesión de Cloudflare abierta (`npx wrangler@4.160.0 login`) en la cuenta donde está el dominio `frecu.app`:

```sh
bash verificar.sh --deploy && npx wrangler@4.160.0 deploy
```

Las fuentes se guardan en caché un año como inmutables: si cambias un `.woff2`, cámbiale también el nombre (y su ruta en `public/fuentes.css`).
