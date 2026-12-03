---
kind: quick
---

# Cifra de la hoja Invitar en docs/rendimiento.md tras P446

## Objetivo

`docs/rendimiento.md` vuelve a decir la verdad sobre la hoja Invitar. Tras el cambio del QR en una imagen (P446, develop b798dfb), el raster p50 de la hoja en reposo bajó de 5,8 a 2,9 ms en el SM-S948B y cumple el ≤ 3 ms de la épica. El documento todavía dice que no lo cumple.

## Archivos

- modificar docs/rendimiento.md — cifras de la hoja Invitar tras P446 y AC6 cumplido.

## Tareas

- [ ] T1: Añadir la medición tras P446 y corregir la lectura y el criterio de la hoja Invitar
  - files: docs/rendimiento.md
  - verify: grep -q '2,9' docs/rendimiento.md && ! grep -q 'no cumple (5,8 ms)' docs/rendimiento.md
