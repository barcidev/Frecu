---
kind: standard
epic: 20261118-voz-en-movimiento-bufer-de-jitter-que-no
slice: C3
---

# Nativo: filtro de viento a 250 Hz y dispositivos de audio en uso

## Objetivo

El filtro de viento corta más grave (paso alto a 250 Hz en vez de 150 Hz) en Android e iOS, porque en la moto el viento saturaba el micrófono (P421). El canal `frecu/audio_route` responde qué micrófono y qué salida se usan de verdad (`devices`), para que el registro de diagnóstico lo diga (lo usa el corte C4).

## Fuera de alcance

- La lectura en Dart, el muestreador y el comentario del corte en `wind_filter_datasource.dart` (corte C4).
- Cambiar el texto del ajuste del viento: «quita el retumbo del viento y del motor» sigue siendo cierto.
- Supresión de viento adaptativa, avisos de micrófono o PTT por defecto en movimiento.
- Elegir otro micrófono que el de la ruta.

## Supuestos

- A1: La inteligibilidad de la voz está entre 300 Hz y 3,4 kHz (banda telefónica). Un Butterworth de 4.º orden a 250 Hz atenúa ~0,9 dB a 300 Hz, ~0,1 dB a 400 Hz, ~8 dB a 200 Hz, ~18 dB a 150 Hz y ~32 dB a 100 Hz (a 150 Hz eran 0,4 dB a 200 Hz y 14 dB a 100 Hz), donde está casi toda la energía del viento y del motor. La fundamental de una voz grave baja, pero el tono se sigue oyendo por sus armónicos.
  - impacto: alto
- A2: En Android, `AudioManager.activeRecordingConfigurations` (API 24+) devuelve las grabaciones de la propia app con su `audioDevice`, el micrófono que se usa de verdad; `communicationDevice` (API 31+) es el dispositivo de comunicación fijado.
  - impacto: alto
- A3: Los nombres de los Bluetooth pueden ser personales («AirPods de …»): de ellos solo se da el tipo. De los demás (cable, USB, integrados) tipo y nombre.

## Criterios de aceptación

- AC1: CUANDO el filtro de viento está encendido ENTONCES el paso alto es un Butterworth de 4.º orden a 250 Hz, igual en Android (`WindFilter.kt`) y en iOS (`AppDelegate.swift`), y docs/audio.md lo dice.
  - test: manual
- AC2: CUANDO se llama `devices` en `frecu/audio_route` ENTONCES Android responde `{in, out}` con el micrófono de la grabación activa y el dispositivo de comunicación, e iOS `{in, out}` con las entradas y salidas de `currentRoute`; cada uno como `tipo` o `tipo:nombre`, varios unidos con `+`, sin el nombre de los Bluetooth, y nulo si no hay. En iOS `setRoute` sigue sin implementarse.
  - test: manual
- AC3: CUANDO se compila el APK debug ENTONCES el Kotlin compila.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt — corte a 250 Hz
- modificar ios/Runner/AppDelegate.swift — corte a 250 Hz y `devices` en `frecu/audio_route`
- modificar docs/audio.md — corte del viento y método `devices`
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt — método `devices`

## Tareas

- [x] T1: Filtro de viento a 250 Hz en Android e iOS
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt, ios/Runner/AppDelegate.swift, docs/audio.md
  - ac: AC1, AC3
  - verify: flutter build apk --debug
- [x] T2: Dispositivos de audio en uso por `frecu/audio_route`
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt, ios/Runner/AppDelegate.swift, docs/audio.md
  - ac: AC2, AC3
  - verify: flutter build apk --debug

## Riesgos

- R1: 250 Hz adelgaza las voces graves — sigue siendo opcional (Ajustes › Voz) y a 300 Hz cae menos de 1 dB; se oirá en la prueba en moto.
- R2: `AppDelegate.swift` está cerca del límite de 500 líneas — el canal iOS se escribe compacto.

## Cierre

### Resumen

El paso alto del viento sube de 150 a 250 Hz en Android e iOS (<1 dB a 300 Hz, ~18 dB a 150 Hz, ~32 dB a 100 Hz). `frecu/audio_route` responde `devices` con `{in, out}`: en Android el micrófono de la grabación activa y el dispositivo de comunicación; en iOS las entradas y salidas de `currentRoute`. Compilan el APK debug y la app de iOS para simulador (`flutter build ios --simulator --debug`, sin ejecutarla).

### Desviaciones

- El comentario de `wind_filter_datasource.dart` (150 Hz) pasa al corte C4, para que este corte quede en dos módulos.

### Decisiones

- Tipos con nombres cortos (`usb_headset`, `earpiece`, `bt_sco`, `ble_headset`, …; `t<n>` si no se conoce). De los Bluetooth y audífonos para sordera solo el tipo.
- En iOS el canal `frecu/audio_route` solo responde `devices`; `setRoute` sigue «no implementado», como antes sin canal.
- El texto del ajuste del viento no cambia.

### Pendientes

- Oír en moto el filtro a 250 Hz (viento y voz grave) y comprobar con el registro que `devices` da el micrófono USB-C de los audífonos en el Samsung.
