# Rendimiento

Medición de fluidez en un teléfono real y su resultado tras la épica `20261202-fluidez-60-fps-y-fallos`.

- Teléfono: Samsung SM-S948B, Android 17 (API 37), pantalla a 120 Hz.
- Modo: profile, con Impeller (el motor por defecto en Android).
- Presupuesto por frame: 8,3 ms a 120 Hz y 16,7 ms a 60 Hz. Un frame «por encima de 16 ms» no llegaría ni a 60 fps.

## Cómo se mide

1. `flutter build apk --profile` y `adb install -r build/app/outputs/flutter-apk/app-profile.apk` (conserva los datos y los permisos).
2. Abrir la app. Logcat imprime `Dart VM service is listening on http://127.0.0.1:<puerto>/<token>/`; reenviar el puerto con `adb forward tcp:<puerto> tcp:<puerto>`.
3. Un script Dart se conecta a `ws://127.0.0.1:<puerto>/<token>/ws`, llama a `streamListen` con `Extension` y guarda cada evento `Flutter.Frame` (build y raster en µs) con el nombre de la escena en curso.
4. Las escenas se recorren con `adb shell input tap` y `swipe`, siempre en el mismo orden. Por escena se resumen p50, p90 y p99 de build y de raster, y el % de frames por encima de 16 ms (un frame cuenta si su build o su raster pasa).
5. Para repetir solo las escenas del inicio y de Ajustes sin scripts propios está `integration_test/perf_test.dart` (ver [fases.md](fases.md)). Ojo: al terminar, `flutter drive` desinstala la app.

## Antes y después

- Antes: develop 479917e, el 2026-12-02.
- Después: develop 3fc6525, con los cortes C1–C12 y C14 de la épica.
- Mismo teléfono, mismo APK profile y misma secuencia. El número de frames depende de cuánto duró cada escena: en las transiciones, más frames en el mismo tiempo es mejor (antes se perdían).

| Escena | Frames antes / después | Build p90 (ms) | Raster p50 (ms) | Raster p90 (ms) | Frames > 16 ms |
|---|---|---|---|---|---|
| Inicio en reposo | 2158 / 12037 | 1,2 → 1,1 | 1,9 → 1,7 | 2,0 → 1,8 | 0,0 % → 0,0 % |
| Onda inicio → Crear frecu | 111 / 213 | 1,3 → 1,4 | 9,5 → 2,9 | 34,3 → 8,3 | 37,8 % → 0,9 % |
| Paso 2 a 3 de Crear | 2770 / 885 | 1,2 → 1,4 | 1,9 → 1,9 | 2,3 → 3,1 | 0,0 % → 0,0 % |
| Abrir la frecu | 522 / 563 | 2,2 → 2,1 | 2,1 → 1,9 | 2,2 → 4,3 | 5,0 % → 0,2 % |
| Sala en reposo | 1348 / 639 | 1,9 → 1,8 | 2,1 → 1,9 | 2,2 → 2,0 | 0,7 % → 0,0 % |
| PTT mantenido | 481 / 470 | 1,4 → 2,1 | 1,2 → 2,5 | 2,7 → 3,3 | 0,0 % → 0,0 % |
| Hoja Invitar abierta | 2001 / 1126 | 4,3 → 1,9 | 5,9 → 5,8 | 6,9 → 6,5 | 0,4 % → 0,8 % |
| Cerrar la hoja Invitar | 480 / 483 | 3,7 → 1,9 | 2,2 → 2,0 | 6,5 → 5,8 | 0,8 % → 0,8 % |
| Hoja Cerrar frecu | 1010 / 3718 | 2,0 → 1,9 | 2,8 → 2,6 | 3,0 → 2,8 | 1,0 % → 0,8 % |
| Cerrar la frecu | 460 / 473 | 0,7 → 0,6 | 1,3 → 1,1 | 1,4 → 2,5 | 2,0 % → 0,2 % |
| Ajustes: desplazarse | 934 / 985 | 0,7 → 0,7 | 1,9 → 1,7 | 2,5 → 2,1 | 0,1 % → 0,1 % |
| Por IP | 1724 / 840 | 1,4 → 1,4 | 2,8 → 2,7 | 3,0 → 2,9 | 0,1 % → 0,1 % |
| Escanear | 863 / 896 | 0,5 → 0,7 | 1,0 → 1,0 | 1,1 → 1,8 | 1,5 % → 0,0 % |

Lectura:

- **Onda de inicio a Crear frecu**: era el tirón visible. Quitar el `MaskFilter.blur` del aro (C1) bajó el raster p90 de 34,3 a 8,3 ms y los frames por encima de 16 ms del 37,8 % al 0,9 %. Ahora entrega el doble de frames en la misma animación.
- **Abrir y cerrar la frecu**: los frames por encima de 16 ms bajaron del 5,0 % al 0,2 % y del 2,0 % al 0,2 %.
- **Hoja Invitar**: el build p90 bajó de 4,3 a 1,9 ms porque el QR ya no se reconstruye (C2), pero el raster sigue en 5,8 ms p50. Con Impeller el `RepaintBoundary` no guarda el raster, así que los miles de módulos del QR se vuelven a dibujar en cada frame del barrido. Cabe a 120 Hz (menos de 8,3 ms), pero no llegaba a los 3 ms que pedía la épica. La hoja Cerrar frecu, con el mismo desenfoque de `FrSheet` y sin QR, se queda en 2,6 ms, así que el desenfoque no es lo que cuesta. El cambio siguiente (P446) lo resolvió: ver «Hoja Invitar tras P446».
- **Reposo**: el inicio y la sala siguen pintando a 120 Hz por sus animaciones de ambiente, con un raster de unos 2 ms por frame. Los pasos de Crear sin animación ya no pintan cuando están quietos.

### Criterio de la épica (AC6)

- Onda de inicio a Crear frecu con menos del 10 % de frames por encima de 16 ms: cumple (0,9 %).
- Onda al abrir la frecu con menos del 10 %: cumple (0,2 %).
- Hoja Invitar en reposo con raster p50 ≤ 3 ms: no cumplía al cerrar la épica (5,8 ms); cumple tras P446 (2,9 ms).
- Reposo con raster p90 ≤ 3,3 ms: cumple (1,8 ms en el inicio y 2,0 ms en la sala).

### Hoja Invitar tras P446

El QR se dibuja una vez en una imagen (`SnapshotWidget` en `InviteQr`, develop b798dfb), y en pantalla queda un solo `drawImageRect` en lugar de los miles de círculos de cada frame. Se midió en el mismo teléfono y con la misma secuencia, el 2026-12-02.

| Escena | Raster p50 (ms) | Raster p90 (ms) | Frames > 16 ms |
|---|---|---|---|
| Hoja Invitar en reposo | 5,8 → 2,9 | 6,3 → 3,0 | 0,6 % → 0,0 % |
| Abrir la hoja Invitar | 5,8 → 2,9 | 6,6 → 4,6 | 0,9 % → 0,1 % |

El QR se ve igual: a tamaño real, sus puntos siguen redondos y nítidos.

### `perf_test.dart` (después)

| Escena | Frames | Build p50 / p90 / p99 (ms) | Raster p50 / p90 / p99 (ms) | > 8 ms | > 16 ms |
|---|---|---|---|---|---|
| inicio_reposo | 247 | 0,9 / 1,1 / 1,3 | 1,7 / 1,8 / 2,1 | 0,0 % | 0,0 % |
| onda_crear_frecu | 108 | 1,3 / 1,6 / 2,8 | 3,7 / 9,4 / 16,1 | 14,8 % | 1,9 % |
| paso1_a_paso2 | 155 | 1,0 / 1,2 / 1,9 | 1,8 / 3,1 / 5,2 | 0,6 % | 0,0 % |
| volver_a_paso1 | 72 | 1,1 / 1,2 / 1,4 | 1,8 / 2,8 / 3,2 | 0,0 % | 0,0 % |
| volver_al_inicio | 182 | 1,0 / 1,2 / 1,7 | 1,8 / 2,8 / 4,3 | 0,0 % | 0,0 % |
| ajustes_entrar | 153 | 0,5 / 1,5 / 4,9 | 1,8 / 2,9 / 5,5 | 1,3 % | 0,7 % |
| ajustes_desplazar | 424 | 0,5 / 1,2 / 1,6 | 1,7 / 2,4 / 4,8 | 0,5 % | 0,2 % |
| ajustes_volver | 156 | 1,0 / 1,5 / 2,9 | 1,9 / 2,9 / 4,1 | 0,0 % | 0,0 % |

## Prueba a mano

En el mismo SM-S948B, el 2026-12-02, con develop 3fc6525 (APK profile). La frecu estaba en la red que crea Frecu (zona Wi-Fi local de Android) y sin nadie más conectado. Cada punto se comprobó con `adb` (`dumpsys wifi`, `dumpsys notification`, `dumpsys media_session` y `dumpsys audio`) y con capturas.

- **Abrir la frecu**: crea la red («AndroidShare_…», `ROLE_SOFTAP_LOCAL_ONLY` en `dumpsys wifi`) y abre la sala. ADB por Wi-Fi siguió conectado: el teléfono mantiene a la vez la Wi-Fi de la casa y la zona local.
- **PTT**: al mantener, la sala muestra «Al aire» con el tiempo; al soltar, vuelve a «Mantén».
- **Hoja Invitar**: abre con el QR, la nota, el código, la dirección y la red con su clave, y cierra con la X.
- **Tarjeta de la frecu** (notificación con estilo de reproductor):
  - Muestra «Frecu de Jorge · Al aire · esperando a tu grupo».
  - Mientras se habla, el texto pasa a «Al aire · 00:02» y el botón «Hablar» a «Cortar».
  - «Hablar» desde la tarjeta abre el micrófono y «Cortar» lo cierra.
  - «Salida de audio» recorre Altavoz → Auricular → reloj Bluetooth → Altavoz.
  - «Cerrar la frecu» cierra la frecu: aparece «Fin de la transmisión», la zona local se apaga, la tarjeta desaparece y el servicio termina.
  - Sin una segunda persona no se pudo ver el nombre de otra persona hablando en la tarjeta.
- **Deslizar desde recientes con la frecu abierta** (con «Hablar con el botón de volumen» activo, que deja la sesión de medios de Frecu con `volumeType=REMOTE`):
  - La zona local se apaga.
  - La tarjeta y la sesión de medios de Frecu desaparecen y el proceso termina.
  - Los botones de volumen vuelven a mover el volumen del sistema (multimedia 11 → 12 → 11).
  - Al abrir Frecu otra vez, arranca en el inicio sin restos de la frecu.

Hallazgos:

- La app solo pide el permiso de notificaciones en la bienvenida. Tras reinstalar, Android restauró la copia de seguridad (nombre y bienvenida hecha) pero no los permisos, así que Frecu no volvió a pedirlo y la tarjeta no aparecía hasta activarlo a mano en los ajustes del sistema.
  - Lo resolvió P477 (develop 1c975a8): ahora la app pide el permiso al abrir o entrar a una frecu en Android si falta y el sistema aún puede pedirlo.
  - Probado en el mismo teléfono con el permiso retirado: al abrir la frecu aparece el diálogo de notificaciones sobre la sala, sin bloquearla.
  - Al concederlo, la tarjeta («Frecu de Jorge · Al aire · esperando a tu grupo», con sus tres botones) aparece en el panel en ese momento.
  - Al cerrar la frecu desaparece.
- `flutter drive` desinstala la app al terminar (ver [fases.md](fases.md)).
