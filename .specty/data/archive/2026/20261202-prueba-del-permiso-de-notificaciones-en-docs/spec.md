---
kind: quick
---

# Prueba del permiso de notificaciones en docs/rendimiento.md (P477)

## Objetivo

`docs/rendimiento.md` todavía dice que Frecu nunca vuelve a pedir el permiso de notificaciones. El cambio de P477 (develop 1c975a8) ya lo pide al abrir o entrar a una frecu, y en el SM-S948B se comprobó que, al concederlo, la tarjeta aparece en ese momento (P482). Se deja la prueba escrita.

## Archivos

- modificar docs/rendimiento.md — hallazgo del permiso de notificaciones resuelto y su prueba en el teléfono.

## Tareas

- [x] T1: Actualizar el hallazgo del permiso de notificaciones con la prueba tras P477
  - files: docs/rendimiento.md
  - verify: grep -q 'P477' docs/rendimiento.md

## Cierre

### Resumen

Hallazgo del permiso de notificaciones en docs/rendimiento.md marcado como resuelto por P477, con su prueba en el SM-S948B: diálogo al abrir la frecu y tarjeta al concederlo.
