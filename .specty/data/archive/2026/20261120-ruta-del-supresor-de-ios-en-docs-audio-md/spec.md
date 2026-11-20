---
kind: standard
---

# Ruta del supresor de iOS en docs/audio.md

## Objetivo

`docs/audio.md` dice que el supresor de viento de iOS está en `AppDelegate.swift`, pero quedó en `ios/Runner/WindSuppressor.swift`; corregir la ruta para quien lo busque.

## Fuera de alcance

- Cambiar código o el resto de la documentación.

## Supuestos

- A1: El supresor de iOS vive solo en `ios/Runner/WindSuppressor.swift` (épica del 2026-11-20).

## Criterios de aceptación

- AC1: CUANDO se lee el filtro de viento en `docs/audio.md` ENTONCES nombra `ios/Runner/WindSuppressor.swift` y no `AppDelegate.swift` para el supresor.
  - test: manual

## Archivos

- modificar docs/audio.md — ruta del supresor de iOS

## Tareas

- [x] T1: Corregir la ruta del supresor de iOS
  - files: docs/audio.md
  - ac: AC1
  - verify: grep -q "ios/Runner/WindSuppressor.swift" docs/audio.md

## Cierre

### Resumen

`docs/audio.md` nombra `ios/Runner/WindSuppressor.swift` como el supresor de viento de iOS.

### Desviaciones

- Ninguna.

### Decisiones

- Ninguna.

### Pendientes

- Ninguno.
