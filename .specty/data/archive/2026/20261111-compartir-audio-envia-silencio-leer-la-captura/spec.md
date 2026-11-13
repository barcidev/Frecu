---
kind: quick
---

# Compartir audio envía silencio: leer la captura con el tamaño del búfer de WebRTC

## Objetivo

«Compartir audio» (Android) llega en silencio a los invitados con cualquier app: la fábrica de envío no graba (`setAudioRecordEnabled(false)`) y en ese camino WebRTC llama al `AudioBufferCallback` con `bytes = 0`, así que `FrecuShareAudio.onCaptureBuffer` lee 0 bytes de la captura, nunca la consume y envía ceros. Con este cambio lee la capacidad del búfer de WebRTC (10 ms: 1920 bytes en estéreo a 48 kHz), y el audio del teléfono vuelve a sonar en los invitados. Resuelve P288 y P280.

Criterio: con el audio compartido activo y algo sonando (YouTube, Chrome), `onCaptureBuffer` lee `target.capacity()` bytes de la captura aunque `bytes` sea 0; mide el nivel con lo leído y pausa los enlaces solo si la lectura falla o no hay captura. En un invitado se oye el audio y el nivel se mueve (prueba manual en teléfono real: no hay pruebas de Kotlin en el repo).

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt — leer la capacidad del búfer en `onCaptureBuffer` y actualizar el KDoc de la clase y de la función

## Tareas

- [x] T1: Leer la captura con la capacidad del búfer de WebRTC
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt
  - verify: flutter build apk --debug

## Cierre

### Resumen

onCaptureBuffer lee target.capacity() (10 ms) en vez de minOf(bytes, capacity), porque WebRTC pasa bytes = 0; KDoc actualizado. Sin pruebas de Kotlin en el repo: verificación manual en teléfono real.
