---
kind: quick
---

# Estilo de kicker en 404 y privacidad de la landing

## Objetivo

Las páginas `/404` (`web/public/404.html`) y `/privacidad` (`web/public/privacidad.html`, generada por `web/generar_privacidad.py`) muestran `<span class="kicker t-label"><i></i>…</span>` sin su línea horizontal lima porque no cargan `vendor/screens.css`, donde están definidas `.kicker` y `.kicker i`. Al enlazar `vendor/screens.css` antes de `landing.css` en ambas páginas (igual que `index.html` y `unirse.html`), el kicker muestra el mismo trazo lima que en la landing. Resuelve P236.

## Archivos

- modificar web/public/404.html — enlazar `/vendor/screens.css` antes de `/landing.css`
- modificar web/generar_privacidad.py — incluir `vendor/screens.css` antes de `landing.css` en la plantilla HTML
- modificar web/public/privacidad.html — regenerar desde `web/generar_privacidad.py` con `python3 web/generar_privacidad.py`

## Tareas

- [x] T1: Cargar `vendor/screens.css` en 404 y privacidad para estilizar `.kicker`
  - files: web/public/404.html, web/generar_privacidad.py, web/public/privacidad.html
  - verify: bash web/verificar.sh && grep -q 'href="/vendor/screens.css"' web/public/404.html && grep -q 'href="vendor/screens.css"' web/public/privacidad.html

## Cierre

### Resumen

Enlazado vendor/screens.css en 404.html y generar_privacidad.py, y regenerado privacidad.html
