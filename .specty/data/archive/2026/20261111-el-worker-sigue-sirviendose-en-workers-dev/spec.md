---
kind: quick
---

# El Worker sigue sirviéndose en workers.dev además de join.frecu.app

## Objetivo

Al publicar el Worker `frecu-cloud` con el dominio `join.frecu.app`, Wrangler 4 desactivó la URL de workers.dev porque `wrangler.toml` no la declaraba, y las versiones de la app compiladas con `FRECU_CLOUD_URL=https://frecu-cloud.jorgepalacio1995.workers.dev` reciben 404 en todo. Con `workers_dev = true` en la raíz de `wrangler.toml`, cada despliegue mantiene las dos URL: `join.frecu.app` y workers.dev.

## Archivos

- modificar cloud/wrangler.toml — añadir `workers_dev = true` en la raíz, junto a `routes`, y ajustar el comentario
- modificar cloud/README.md — explicar en el despliegue que `workers_dev = true` mantiene la URL de workers.dev

## Tareas

- [x] T1: Declarar workers_dev en wrangler.toml y documentarlo
  - files: cloud/wrangler.toml, cloud/README.md
  - verify: cd cloud && grep -Eq '^workers_dev = true' wrangler.toml && npm run typecheck && npm test && npx wrangler deploy --dry-run

## Cierre

### Resumen

workers_dev = true en la raíz de cloud/wrangler.toml, junto a routes, con su comentario; el README de cloud explica que esa línea mantiene la URL de workers.dev al publicar con routes
