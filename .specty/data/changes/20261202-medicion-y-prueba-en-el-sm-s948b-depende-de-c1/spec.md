---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C13
---

# Medición y prueba en el SM-S948B, depende de C1 a C12 y C14 (manual)

## Objetivo

Medir en el Samsung SM-S948B, con la épica completa en develop, si las transiciones y las hojas ya van a 60 fps o más, y probar a mano que lo nativo que cambió (limpieza al deslizar desde recientes, tarjeta de la frecu) funciona. Las cifras de antes y de después, y cómo se midieron, quedan en `docs/rendimiento.md` para repetirlas.

## Fuera de alcance

- Cambiar código de la app: si algo no cumple, se anota como pendiente con `specty memory add`.
- Medir en otros teléfonos (gama media, Android 7, iPhone).
- Probar más de 4 h con TURN (renovación de credenciales).

## Supuestos

- A1: La medición del antes (develop 479917e, en el mismo teléfono, con el mismo APK profile y el mismo método) sirve de referencia.
- A2: Con Impeller, el raster por frame del VM service (`Flutter.Frame`) es la medida que importa para los tirones.
  - impacto: alto

## Criterios de aceptación

- AC1: CUANDO se mide en el SM-S948B en modo profile con develop al día ENTONCES la onda de inicio a Crear frecu y la de abrir la frecu tienen menos del 10 % de sus frames por encima de 16 ms, la hoja Invitar en reposo tiene raster p50 ≤ 3 ms y el reposo sigue con raster ≤ 3,3 ms en p90 (AC6 de la épica).
  - test: manual
- AC2: CUANDO se prueba en el SM-S948B ENTONCES deslizar la app desde recientes con una frecu abierta devuelve los botones de volumen al sistema y apaga la zona Wi-Fi local, la tarjeta de la frecu sigue mostrando quién habla y sus botones funcionan, y abrir y cerrar la frecu, PTT y la hoja Invitar funcionan como antes (AC17 de la épica).
  - test: manual
- AC3: CUANDO se abre `docs/rendimiento.md` ENTONCES tiene el método de medición, la tabla de antes y después por escena y el resultado de la prueba a mano.

## Diseño

- APK profile de develop instalado con `adb install -r`; la URI del VM service se toma de logcat y se reenvía con `adb forward`.
- Un script Dart escucha `Flutter.Frame` y escribe una línea por frame con la escena en curso; un script de Python da n, p50/p90/p99 de build y raster, % de frames por encima de 8 y 16 ms y el máximo.
- Las escenas se recorren con `adb shell input tap/swipe`, igual que en la medición del antes.
- Además se corre `integration_test/perf_test.dart` con `flutter drive --profile`.

## Archivos

- crear docs/rendimiento.md — método, cifras de antes y después y prueba a mano en el SM-S948B.

## Tareas

- [ ] T1: Medir las escenas en el SM-S948B en profile y correr `perf_test.dart` con `flutter drive --profile`
  - files: docs/rendimiento.md
  - ac: AC1
  - verify: test -f docs/rendimiento.md
- [ ] T2: Probar a mano deslizar desde recientes, la tarjeta de la frecu, PTT e Invitar
  - files: docs/rendimiento.md
  - ac: AC2
  - verify: test -f docs/rendimiento.md
- [ ] T3: Dejar en `docs/rendimiento.md` el método, la tabla y el resultado de la prueba a mano
  - files: docs/rendimiento.md
  - ac: AC3
  - verify: grep -q 'Antes' docs/rendimiento.md && grep -q 'Después' docs/rendimiento.md && grep -q 'recientes' docs/rendimiento.md

## Riesgos

- R1: El ADB inalámbrico se corta a mitad de la medición. Mitigación: repetir solo las escenas afectadas y anotarlo.
- R2: Las cifras varían entre corridas por temperatura o carga del teléfono. Mitigación: misma secuencia que el antes, con el teléfono en reposo; si una escena queda al límite, repetirla.
