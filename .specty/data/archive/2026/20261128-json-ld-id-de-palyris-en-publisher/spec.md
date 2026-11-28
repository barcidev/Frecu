---
kind: quick
---

# JSON-LD: @id de Palyris en publisher

## Objetivo

En el JSON-LD de la landing (web/public/index.html), los dos `publisher` (de `MobileApplication` y de `WebSite`) llevan el mismo `@id` que usa palyris.com para su organización, `https://palyris.com/#empresa`, para que Google entienda que Frecu es de esa empresa. Cada `publisher` queda así, con `@id` primero y el resto sin tocar: `"publisher": { "@id": "https://palyris.com/#empresa", "@type": "Organization", "name": "Palyris", "url": "https://palyris.com/" }`. No cambia nada más del archivo (ni `author`, ni textos, ni sitemap.xml); la comprobación del sitio compara el `publisher` por igualdad exacta, así que se le añade el `@id`.

## Archivos

- modificar web/public/index.html — `"@id": "https://palyris.com/#empresa"` en los dos objetos `publisher` del JSON-LD
- modificar web/verificar.sh — el `publisher` esperado incluye `'@id': 'https://palyris.com/#empresa'`

## Tareas

- [x] T1: @id de Palyris en los dos publisher del JSON-LD y en su comprobación
  - files: web/public/index.html, web/verificar.sh
  - verify: bash web/verificar.sh && node --test web/test/escaner.test.mjs web/test/unirse.test.mjs

## Cierre

### Resumen

Añadido "@id": "https://palyris.com/#empresa" (primero) en los dos publisher del JSON-LD de web/public/index.html (MobileApplication y WebSite); web/verificar.sh exige ese @id en el publisher esperado (se vio fallar antes del cambio en index.html).
