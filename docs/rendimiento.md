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

## Batería, voz, notificación y TURN (épica de eficiencia, C9)

Prueba de AC19 de la épica `20261117-eficiencia-seguridad-del-worker-y-diagnostico`, en el mismo SM-S948B, del 2026-12-02 al 2026-12-03.

- Después: develop 9df1f05.
- Antes: develop 8c3f412, el del 2026-11-17 justo antes del primer commit de la épica. No tiene `setInBackground` (C1) en `libapp.so`.
- Las dos se compilaron igual: APK profile con `--dart-define=FRECU_CLOUD_URL=https://join.frecu.app`, sin relé forzado, instalado con `adb install -r`.
- El Worker en producción es la versión 2e9b4cd7 del 2026-11-17, que ya tiene C4 y C5. No se desplegó nada.

### Cómo se mide la batería

1. El Samsung, desenchufado, abre una frecu «Por internet» y entra un invitado web desde el navegador del Mac. El navegador no tiene micrófono, así que el invitado solo escucha. Nadie habla.
2. Se apaga la pantalla con `adb shell input keyevent KEYCODE_SLEEP` y, 15 s después, se toma la foto inicial:
   - el tiempo de CPU del proceso de Frecu (utime + stime de `/proc/<pid>/stat`, en ticks de 10 ms);
   - el contador de carga de `dumpsys battery`, en pasos de 5 mAh.
3. A los 30 min se toma la foto final, sin encender la pantalla.
4. Con `dumpsys batterystats --history` se comprueba que nadie encendió la pantalla durante la corrida. No se reinician las estadísticas del sistema.

Dos corridas se descartaron y se repitieron:

- En la primera de develop, el teléfono se usó 16 de los 30 min.
- En la primera de antes, la pantalla quedó encendida 10 min.

Con la pantalla encendida y Frecu al frente, el CPU de Frecu fue de 385–521 s en 30 min. Con la pantalla apagada fue 10–15 veces menor.

### Batería: 30 min con la pantalla apagada

| | Antes (8c3f412) | Después (9df1f05) | Cambio |
|---|---|---|---|
| Duración | 30,0 min | 30,8 min | |
| CPU de Frecu | 198,9 s (6,6 s/min) | 30,7 s (1,0 s/min) | −85 % |
| Caída de carga | 85 mAh (2,83 mAh/min) | 45 mAh (1,46 mAh/min) | −48 % |
| Temperatura | 27,3 → 26,8 °C | 27,5 → 25,5 °C | |

- Hubo un encendido breve en cada corrida:
  - con develop, 4 s;
  - con la versión de antes, 37 s en la pantalla de bloqueo.
- Con develop, la foto final llegó 46 s tarde porque se cayó ADB. Por eso se compara por minuto.
- Hay una sola corrida por versión y el contador de carga va en pasos de 5 mAh.
- Por qué baja: la versión de antes envía audio sin parar aunque nadie hable. El invitado web recibió de ella 8,8 MB (94 000 paquetes) en 31 min. Con develop llegaron unos 1 424 paquetes en una hora.

### Batería: 10 min con audio compartido y la pantalla apagada

Se usó la misma frecu «Por internet» con el invitado web. Frecu compartía el audio de YouTube Music, que reproducía una canción local de 11 min al frente. La pantalla estaba apagada. La web recibió la canción a 96 kbps, con nivel 0,43 y 0,3 % de audio ocultado.

| | Antes (8c3f412) | Después (9df1f05) | Cambio |
|---|---|---|---|
| Duración | 11,35 min | 10,0 min | |
| CPU de Frecu | 86,9 s (7,65 s/min) | 138,3 s (13,8 s/min) | +81 % |
| Caída de carga | 50 mAh (4,41 mAh/min) | 45 mAh (4,49 mAh/min) | igual |
| Temperatura | 32,0 → 28,6 °C | 31,1 → 28,4 °C | |

- Con audio compartido la batería no baja: la caída de carga es la misma, dentro del paso de 5 mAh.
- El CPU de Frecu sube, pero con una corrida por versión no se puede atribuir:
  - Con develop, lo que más gasta es el hilo `AudioRecordJava` de la captura compartida: 66 s, un 9 % de un núcleo.
  - Esa captura (`FrecuShareAudio.kt`) no cambió entre las dos versiones y no pasa por la cadena de la voz.
- Problemas en la corrida de antes:
  - La foto final llegó 80 s tarde porque se cayó ADB.
  - La canción terminó unos 55 s antes de esa foto.
  - La pantalla estuvo encendida 26 s (3 veces) entre las dos fotos.
- En la corrida de develop no se encendió la pantalla.
- La Grabadora de Voz de Samsung no deja captar su audio: llegaba en silencio. Por eso se usó YouTube Music.

### TURN con relé forzado

Se probó con tres participantes, todos forzados al relé:

- el Samsung, como anfitrión, con un APK de develop que añade `--dart-define=FRECU_FORCE_RELAY=true`;
- un simulador iOS (iPhone 17 Pro Max, debug) con los mismos dos defines, como invitado de app;
- el invitado web, con `&relay=1` después del código.

Resultados en la frecu BT5D6S:

- El invitado web obtuvo credenciales (`turn status=200`). Su diagnóstico muestra los dos enlaces, con el Samsung y con el simulador, en `pair=relay/udp(udp)->relay`.
- El simulador entró con el enlace `frecu://` («EN LÍNEA · 3/6»). Su registro muestra `FRECU_FORCE_RELAY=true` y ningún `TURN credentials refused` ni `Could not fetch TURN`.
- El Samsung no deja registro: la versión profile no escribe en logcat. Pero con el relé forzado solo podía conectar por el relé, y su enlace con la web quedó en `relay` en las dos puntas. Eso prueba que obtuvo credenciales (supuesto A4 de la spec).
- La voz pasa entre los tres:
  - con el PTT del Samsung, la web muestra «JORGE · HABLANDO» y el simulador lo ve hablando, con su medidor de salida en movimiento;
  - con el PTT del simulador, el Samsung muestra «SIM IOS · HABLANDO».

### Voz, indicador, atenuación y tarjeta

Se probó en la misma frecu con relé forzado. Como el navegador no tiene micrófono, la voz del Samsung y del simulador fue una voz sintetizada del Mac (`say` y `afplay`), cerca de ellos.

Voz e indicador:

| Prueba | Pantalla encendida | Pantalla apagada |
|---|---|---|
| PTT del Samsung | La web muestra «JORGE · HABLANDO». | Se abre y se cierra con el botón play/pausa de audífonos (`KEYCODE_HEADSETHOOK`, por `adb`). La web muestra «JORGE · HABLANDO» y recibe 7–14 kbps. `dumpsys audio` muestra la grabación `VOICE_COMMUNICATION` «not silenced». |
| Abierto del Samsung | La web muestra «JORGE · HABLANDO» solo mientras suena la voz y recibe 33–45 kbps (13–16 kbps de ruido del cuarto entre frases). | Igual. |

- En Abierto, la voz del Mac en el simulador pone la tarjeta del Samsung en «Sim iOS · hablando».

Atenuación de la música:

- La música fue YouTube Music, que reproducía un archivo local en el Samsung.
- Cuando alguien empieza a hablar, Frecu pide el foco con `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` (`req=3`) y lo suelta al callar.
- El sistema baja la música a 0,2 en 500 ms y la sube al soltar el foco. Pasa igual con el PTT y con el micrófono abierto del simulador.
- En 15 s de silencio en Abierto no atenuó. Con la voz del Mac, la atenuación se soltó hasta 5 s después de que terminó la voz.
- Dos efectos del montaje, no de la app:
  - Con la música alta, el micrófono del Mac la captaba y el simulador en Abierto la tomaba como voz, así que atenuaba sin que nadie hablara.
  - La vista previa de YouTube Music (abrir un archivo local) se detiene cuando otra app pasa al frente: hay que dejarla al frente.

Tarjeta:

- Muestra «Frecu de Jorge», con «Sim iOS · hablando» mientras habla el simulador y «En línea · 3/6» si nadie habla.
- Desde la pantalla de bloqueo (Now Bar de One UI) y desde el panel de notificaciones:
  - «Silenciarme» la cambia a «Silenciado · 3/6» y la web ve a Jorge «SILENCIADO»; «Activar micrófono» lo devuelve.
  - «Salida de audio» recorre Altavoz → Auricular → reloj Bluetooth → Altavoz.
  - «Cerrar la frecu» la cierra, y la web muestra «El anfitrión cerró la frecu».

Enlace con la pantalla apagada:

- Con relé forzado y la pantalla apagada desde hacía un minuto, el enlace del Samsung con la web pasó a `disconnected`. A los 10 s pasó a `failed`, y el Samsung lo volvió a ofrecer y quedó conectado en menos de 1 s.

### Lo que no cubre esta prueba

- Hubo un solo teléfono real. El segundo participante fue el simulador iOS o el invitado web.
  - Sigue pendiente oír la voz entre dos teléfonos.
  - Sigue pendiente la atenuación en un iPhone, donde la hace el procesado de voz (VPIO).
  - Sigue pendiente la batería de un invitado Android con la pantalla apagada.
- El navegador integrado no da micrófono, así que el invitado web solo escuchó. Su PTT no se probó.
- La versión profile no escribe registros de la app en logcat. Los datos salen del diagnóstico de la web (`?diag=1`), del registro del simulador y de `dumpsys`.
- La batería se midió en PTT sin hablar. El consumo en micrófono abierto con la pantalla apagada no se midió.
- AC19 pide otra frecu de 30 min con audio compartido. Se midieron 10 min con cada versión, como acota la spec.
- No se probó Firebase Crashlytics real, ni encender y apagar la zona Wi-Fi con la frecu abierta.

## Arranque: preferencias antes del primer cuadro (2026-12-06)

Hallazgo C de la auditoría del 2026-12-05: antes de `runApp`, `PreferencesRepositoryImpl.load()` hacía 10 lecturas de `shared_preferences` una tras otra (cada una, una ida por el canal de plataforma) y después leía la zona Wi-Fi del almacén cifrado (Keystore / Keychain); además, `bootstrap` esperaba a Firebase antes de empezar a leer.

Ahora:

- `load()` pide las 10 claves en una sola ida (`SharedPreferencesAsync.getAll(allowList: …)`) y lee el almacén cifrado al mismo tiempo, no después.
- `bootstrap` arranca Crashlytics (Firebase) y la lectura de preferencias a la vez; ninguno de los dos lanza.
- El comportamiento no cambia: mismos valores por defecto, la misma migración de la zona Wi-Fi y, si `shared_preferences` o el almacén cifrado fallan, la app arranca con las preferencias por defecto. Única diferencia: un valor guardado con otro tipo (no texto) ahora se lee como el valor por defecto de esa preferencia, en vez de descartarlas todas.

Medición sin teléfono: `test/features/settings/data/preferences_load_timing_test.dart` simula 4 ms por ida a `shared_preferences` y 20 ms para la primera lectura del almacén cifrado, y mide `load()` 20 veces con `Stopwatch` (Mac, `flutter test`; los temporizadores redondean hacia arriba algo más de 1 ms por espera).

| | Idas a `shared_preferences` | El almacén cifrado empieza a | Media de `load()` |
|---|---|---|---|
| Antes (13935305) | 10, en serie | ~52 ms (al final) | 79,7 ms |
| Después | 1 | ~0 ms (en paralelo) | 22,3 ms |

En un teléfono la ganancia depende de cuánto tarde cada ida y la primera lectura del Keystore. Para medirla de verdad: APK profile, la app cerrada del todo, `adb shell am start -W app.frecu.movil/com.frecu.frecu.MainActivity` (su `TotalTime`) o el evento `Flutter.FirstFrame` del VM service, cinco veces antes y cinco después.

## Banner bajo la sala: cómo medirlo (pendiente)

Hallazgo C de la auditoría: el banner de AdMob (`LobbyAdBanner`, un `AdWidget`, vista de plataforma) vive en el inicio, y el inicio sigue montado debajo de la sala. No se pudo medir sin teléfono: `flutter test` no dibuja vistas de plataforma, no hay emulador Android en el Mac y el simulador de iOS solo corre en debug, que no sirve para fps.

Qué se quiere saber: si con el banner cargado la sala pierde frames (composición de la vista de plataforma) o gasta CPU (el `AdView` nativo sigue refrescando aunque la sala lo tape).

1. APK profile de la versión gratis con los ids de prueba públicos de Google: `flutter build apk --profile --dart-define=FRECU_ADMOB_BANNER=ca-app-pub-3940256099942544/9214589741`, con el id de app de prueba `ca-app-pub-3940256099942544~3347511713` en la propiedad de Gradle `FRECU_ADMOB_APP_ID` (ver `docs/plataforma.md`). Instalar con `adb install -r`; no usar `flutter drive`, que desinstala la app al terminar.
2. Con internet, esperar en el inicio a que el banner cargue y abrir una frecu.
3. Medir con el script de «Cómo se mide» (eventos `Flutter.Frame` por el VM service) las escenas «Sala en reposo» y «PTT mantenido», 60 s cada una.
4. Repetir igual sin banner: con Pro, o abriendo la app sin internet para que el banner no cargue.
5. Comparar raster p50/p90 y el % de frames > 16 ms con la tabla de arriba («Sala en reposo»: raster p90 2,0 ms). Para la CPU: `adb shell top -H -p $(adb shell pidof app.frecu.movil)` 60 s en la sala con y sin banner, o una traza de Perfetto.

Si la sala empeora con el banner, la salida es desechar el `AdWidget` mientras la sala esté encima y volver a pedir el anuncio al volver al inicio.
