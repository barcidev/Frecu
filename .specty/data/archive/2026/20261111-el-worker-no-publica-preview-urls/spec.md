---
kind: quick
---

# El Worker no publica Preview URLs

## Objetivo

Al publicar el Worker `frecu-cloud` con `workers_dev = true`, Wrangler 4 avisa de que activa por defecto las Preview URLs: direcciones públicas por versión en workers.dev que Frecu no usa. Con `preview_urls = false` en la raíz de `wrangler.toml` quedan desactivadas de forma explícita (hoy Cloudflare no las genera para Workers con Durable Objects, pero así no depende de eso) y el despliegue deja de mostrar el aviso.

## Archivos

- modificar cloud/wrangler.toml — añadir `preview_urls = false` en la raíz, junto a `workers_dev = true`, con un comentario corto
- modificar cloud/README.md — explicar en el despliegue que `preview_urls = false` desactiva las Preview URLs

## Tareas

- [x] T1: Desactivar las Preview URLs en wrangler.toml y documentarlo
  - files: cloud/wrangler.toml, cloud/README.md
  - verify: cd cloud && grep -Eq '^preview_urls = false' wrangler.toml && npm run typecheck && npm test && out=$(npx wrangler deploy --dry-run 2>&1) && ! printf '%s' "$out" | grep -q preview_urls

## Cierre

### Resumen

preview_urls = false en la raíz de cloud/wrangler.toml, junto a workers_dev = true, con su comentario; el README de cloud lo explica en el despliegue. El ensayo de wrangler ya no muestra el aviso de Preview URLs
