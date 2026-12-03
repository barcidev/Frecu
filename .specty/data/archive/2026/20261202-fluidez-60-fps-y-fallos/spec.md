---
kind: epic
follows:
  - 20261117-eficiencia-seguridad-del-worker-y-diagnostico
---

# Fluidez a 60 fps y fallos de funcionamiento

## Objetivo

Que Frecu no pierda frames en las transiciones y hojas que hoy dan tirones, sin cambiar lo que se ve. Medido en el Samsung SM-S948B en modo profile, la onda al entrar a «Crear frecu» deja el 36–39 % de sus frames por encima de 16 ms, y el QR de la invitación se vuelve a dibujar 120 veces por segundo. También corrige los fallos de la revisión del 2026-12-02 que afectan al funcionamiento:

- la voz entra a la malla después de salir;
- la ruta de audio del sistema cambia fuera de una frecu;
- el audio compartido y la ubicación pasan a la frecu siguiente;
- las credenciales TURN caducan a las 4 h;
- la app se cierra en Android 7;
- quedan recursos vivos al deslizar la app desde recientes.

Además deja una prueba de rendimiento que se puede repetir en cualquier teléfono.

## Fuera de alcance

- Cambiar el aspecto o las animaciones de Portadora. Solo cambia cómo se pintan: lo que se ve queda igual o indistinguible.
- Congelar los bucles de la pantalla que queda bajo una hoja (`TickerMode` bajo `FrSheetRoute`). Cambia lo que se ve, así que queda como propuesta.
- Limitar la app a 60 Hz en pantallas de 120 Hz, o espaciar las animaciones ambientales (sintonizador, malla, núcleo PTT). Hoy cuestan unos 2 ms por frame y forman parte del diseño.
- Bajar la carátula de la notificación a 256 px. La tarjeta de Android la muestra a lo ancho y se vería borrosa.
- Cambiar la lectura de niveles de voz (`getStats` cada 100 ms por enlace). La necesita el detector de voz, y no hay medición con varios pares.
- Crear o soltar las fábricas de WebRTC del audio compartido fuera del hilo principal. Es un riesgo de hilos en WebRTC a cambio de un tirón que solo aparece al empezar o dejar de compartir.
- El Worker (`cloud/`) y el sitio web. Sus pruebas pasan (308 y 32), y el aviso «event handler returned a value» viene de `cloud/test/turn_network.test.ts`.
- P430: el anfitrión iOS recibe 403 de TURN.
- P51: perfilar en un Android de gama media. Esta épica mide en un teléfono de gama alta y deja la herramienta para repetirlo.

## Supuestos

- A1: Medición de partida (2026-12-02, develop 479917e, APK profile arm64, SM-S948B a 120 Hz, eventos `Flutter.Frame` del VM service): en reposo (inicio, sala sin pares, Ajustes con desplazamiento, Por IP) el build queda ≤ 2 ms y el raster ≤ 3,3 ms en p90; la onda de inicio a «Crear frecu», en las dos repeticiones, da raster p50 de 8–10 ms y p90 de 29–36 ms, con el 36–39 % de los frames por encima de 16 ms; abrir la frecu (también onda) da raster p99 de 29 ms; la hoja Invitar da build p99 de 14 ms y raster p50 de 5,9 ms frente a ~2 ms del resto; cerrar la frecu deja un frame máximo de 45 ms.
- A2: El tirón de la onda viene del raster de `_RingPainter` (dos trazos de círculo del tamaño de la pantalla con `MaskFilter.blur` σ 20 y σ 17 en cada frame) y del `colorDodge` a pantalla completa de `_BrightnessPainter` (`fr_transitions.dart`); un aro con `RadialGradient` cuyas paradas siguen la gaussiana del desenfoque se ve igual. El corte mide cada parte antes de decidir.
  - impacto: alto
- A3: El grano de `FrBackdrop` en `BlendMode.overlay` con α ≤ 0,0232 cambia cada canal como mucho 0,14/255 en tema oscuro y 0,40/255 en claro; pre-mezclado sobre el fondo opaco con `srcOver` da el mismo color de 8 bits.
- A4: El `minSdk` efectivo es 24 (`flutter.minSdkVersion` de Flutter 3.47.9): Android 7.0–7.1 instala la app, y `VibrationEffect` (API 26) lanza `NoClassDefFoundError`, que `MethodChannel` no atrapa.
- A5: P381 y P412 son el mismo pendiente (renovar TURN); las credenciales duran 4 h (`TURN_TTL_SECONDS`), y basta con pedirlas de nuevo a las 3,5 h y en cada `welcome` por internet, sin rehacer los enlaces vivos.
- A6: Los fallos de lógica y nativos vienen de una revisión de solo lectura del 2026-12-02; comprobé en el código los principales (`_joinVoice` en `room_provider.dart`, `FrecuHaptics.kt`, `MainActivity.cleanUpFlutterEngine`, `invite_sheet.dart`, `fr_scaffold.dart`, `mic_control_section.dart`, `_handleAudioDevicesChanged` en `voice_repository_impl.dart`, `_begin` en `share_audio_repository_impl.dart`). Cada corte confirma el suyo antes de arreglarlo; si no se confirma, lo descarta y lo anota en la memoria de Specty.
- A7: No hay emulador de Android 7 en este equipo: la vibración en API 24–25 se comprueba compilando y leyendo el código, y la prueba en un Android 7 real queda anotada.

## Criterios de aceptación

- AC1: CUANDO se entra con la onda (inicio, Crear frecu, Escanear, la frecu) ENTONCES su aro luminoso se pinta sin `MaskFilter` (degradado radial con el mismo perfil), su brillo de entrada no usa una mezcla avanzada a pantalla completa si el corte mide que cuesta, y lo pintado a 0,25, 0,5 y 0,75 de la transición coincide con lo de develop dentro de 2/255 por canal (prueba que compara imágenes).
- AC2: CUANDO la hoja Invitar está abierta y el haz avanza ENTONCES el QR se codifica una vez por invitación y su pintor no vuelve a pintar con cada tic (prueba que cuenta las llamadas a `paint`), y se ve igual.
- AC3: CUANDO se pinta una pantalla con grano (`FrBackdrop`) ENTONCES no se usa `BlendMode.overlay` ni `colorFilter` en cada frame (mosaico pre-mezclado sobre el fondo) y los píxeles quedan iguales en 8 bits que con la mezcla anterior, en tema oscuro y claro (prueba).
- AC4: CUANDO se mueven las barras de la ruta de audio de la sala o corre la intro ENTONCES no se reconstruyen widgets con cada tic (pintor con `repaint` dentro de `RepaintBoundary`; prueba que cuenta los `build`); además la hoja y la tira del audio compartido vigilan solo lo que pintan (`select`), `FrSheet` usa `MediaQuery.paddingOf`/`viewPaddingOf`/`viewInsetsOf` en vez de `MediaQuery.of`, y el sintonizador en pausa no anima bajo su opacidad si se confirma.
- AC5: CUANDO se ejecuta `flutter drive --profile` con `integration_test/perf_test.dart` en un teléfono ENTONCES recorre inicio → Crear frecu (sus pasos) → volver y Ajustes con desplazamiento → volver, y escribe por escena un resumen (p50, p90 y p99 de build y raster, y % de frames por encima de 8 ms y de 16 ms); si la primera pantalla es el recorrido de permisos lo dice y termina sin fallar; `docs/fases.md` explica cómo correrla.
- AC6: CUANDO se mide en el SM-S948B en modo profile tras la épica ENTONCES la onda de inicio a Crear frecu y la de abrir la frecu tienen menos del 10 % de sus frames por encima de 16 ms, la hoja Invitar en reposo tiene raster p50 ≤ 3 ms y el reposo sigue con raster ≤ 3,3 ms en p90.
  - test: manual
- AC7: CUANDO se sale de una frecu por internet, o se entra a otra, mientras se piden las credenciales TURN ENTONCES la voz no entra a la malla con el id viejo, no captura el micrófono y no cierra los enlaces de la frecu nueva (prueba con credenciales que llegan tarde).
- AC8: CUANDO se sale de una frecu con `getUserMedia` pendiente y se entra a otra ENTONCES los enlaces de la nueva esperan a su propio micrófono (prueba con medios que tardan).
- AC9: CUANDO una frecu por internet cumple 3,5 h, o llega un `welcome` por internet, ENTONCES se piden credenciales TURN nuevas y los enlaces nuevos (reconexión, alguien que llega, la toma de la frecu) las usan sin rehacer los vivos (prueba con reloj falso).
- AC10: CUANDO no hay frecu y se conectan o desconectan audífonos ENTONCES Frecu no cambia la ruta de audio del sistema (solo recuerda la elegida y la aplica al entrar); CUANDO se sale ENTONCES una reaplicación pendiente no vuelve a fijar la ruta (prueba).
- AC11: CUANDO la frecu se cierra, o se sale de ella, con abierto el permiso de compartir el audio o el de la ubicación ENTONCES al conceder no empieza a compartir nada y en la frecu siguiente no se comparte audio ni ubicación sin pedirlo (pruebas).
- AC12: CUANDO una conexión al servidor del anfitrión no envía `join` en 10 s ENTONCES el servidor la cierra; `stop()` cierra también las que aún no enviaron `join`, y los fallos de código por dirección (`CodeGuard`) se podan con el tiempo (pruebas con puerto efímero).
- AC13: CUANDO la app vibra en Android 7.0–7.1 (API 24–25) ENTONCES usa la API antigua de `Vibrator` y no se cierra; en la API 26 o superior vibra igual que hoy, y `flutter build apk --debug` compila.
- AC14: CUANDO se desliza la app desde recientes con una frecu abierta ENTONCES `cleanUpFlutterEngine` suelta la sesión de medios del PTT por volumen (los botones de volumen vuelven al sistema), la zona Wi-Fi local y la red pedida (`requestNetwork` y `bindProcessToNetwork`).
- AC15: CUANDO se refresca la tarjeta de la frecu sin cambios de texto, carátula ni botones ENTONCES Android no vuelve a llamar a `setMetadata` ni a `setPlaybackState` ni recrea los `PendingIntent`, y una carátula nueva se decodifica fuera del hilo principal; CUANDO `stop` llega antes de que el servicio pase a primer plano, o `ACTION_START` llega sin contenido, ENTONCES el servicio pasa a primer plano antes de pararse y la app no se cierra.
- AC16: CUANDO cambia la red ENTONCES `HotspotNetworkDetector` hace su repaso fuera del hilo principal; en iOS el permiso de vibrar durante la grabación se fija una vez por sesión de audio y no en cada vibración, y XCTest sigue en verde.
- AC17: CUANDO se prueba en el SM-S948B ENTONCES deslizar la app desde recientes con una frecu abierta devuelve los botones de volumen al sistema y apaga la zona Wi-Fi local, la tarjeta de la frecu sigue mostrando quién habla y sus botones funcionan, y abrir y cerrar la frecu, PTT y la hoja Invitar funcionan como antes.
  - test: manual
- AC18: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed lib test integration_test` ENTONCES no hay cambios (hoy falla en `test/features/room/data/wind_features_test.dart`), y `ios/Podfile.lock` incluye el pod `integration_test` (P399).

## Diseño

- Onda: `_RingPainter` dibuja cada capa como un anillo relleno con un `RadialGradient` centrado en el origen, con paradas que reproducen la gaussiana de σ alrededor del radio; el trazo de 1,5 px sin desenfoque queda igual. El brillo de 1,5 a 1 se mide antes de tocarlo y, si cuesta, se busca una alternativa con los mismos píxeles en la paleta oscura de Portadora. El recorte circular (`ClipPath` antialias) se mantiene salvo que la medición lo señale.
- QR: `InviteQrPainter.encode` se guarda en el `State` por `data`, y el `FrLoop` del haz va dentro de un `RepaintBoundary`. Si hace falta, los módulos se pintan una vez en un `ui.Picture` reutilizado.
- Grano: `FrGrain` prepara un mosaico ya mezclado con `ground` por tema. `FrBackdrop` lo pinta con `srcOver` con un único `ImageShader`.
- Voz: `_joinVoice` comprueba tras cada `await` que sigue la misma frecu (`ref.mounted` y el id) y relee el `localParticipantId`. La renovación de TURN es un temporizador en la capa de presentación, que entrega los `iceServers` nuevos a `VoiceRepository` para los enlaces que se creen después.
- Ruta de audio: sin malla activa, `setAudioRoute` guarda `_activeAudioRoute` y no la aplica. `leaveMesh` cancela `_reapplyRoute` e incrementa `_routeTicket`.
- Permisos en curso: el audio compartido y la ubicación llevan un contador que suben `stop`/`_shutdown`. Se comprueba tras el permiso, y si cambió, se suelta lo abierto.
- Nativo Android: la API antigua de `Vibrator` cuando `SDK_INT < O`. `VolumePtt.uninstall()`, `LocalHotspot.stop()` y un `FrecuWifi.release` público se llaman desde `cleanUpFlutterEngine`. `FrecuRoomService` guarda el último contenido mostrado y lo compara antes de tocar la sesión de medios. `HotspotNetworkDetector` usa un `HandlerThread`.

## Cortes

- C1: Onda sin desenfoque por frame (`lib/core/design/motion/fr_transitions.dart` y su prueba en `test/core/design/motion/`)
  - ac: AC1
- C2: QR de la invitación pintado una vez (`lib/features/room/presentation/widgets/invite_sheet.dart` y su prueba)
  - ac: AC2
- C3: Grano pre-mezclado en el fondo (`lib/core/design/widgets/fr_scaffold.dart` y su prueba)
  - ac: AC3
- C4: Menos reconstrucciones en la sala, la intro, las hojas y el audio compartido (`mic_control_section.dart`, `lib/app/intro/frecu_intro.dart`, `share_audio_sheet.dart`, `shared_audio_strip.dart`, `fr_sheet.dart`, `lobby_tuner.dart`; sus pruebas)
  - ac: AC4
- C5: La voz no entra tras salir y TURN se renueva (`room_provider.dart`, `peer_connection_datasource.dart`, `turn_credentials_datasource.dart` si hace falta, `voice_repository_impl.dart` y el contrato `voice_repository.dart` solo para los `iceServers`; sus pruebas)
  - ac: AC7, AC8, AC9
- C6: Ruta de audio solo dentro de una frecu, depende de C5 por `voice_repository_impl.dart` (`voice_repository_impl.dart` y sus pruebas)
  - ac: AC10
  - depends: C5
- C7: El audio compartido y la ubicación no pasan a la frecu siguiente (`share_audio_repository_impl.dart`, `location_provider.dart`, `foreground_service_datasource.dart`; sus pruebas)
  - ac: AC11
- C8: Servidor local con plazo para el `join` y poda de `CodeGuard` (`signaling_server_datasource.dart`, `signaling_connection.dart`; sus pruebas)
  - ac: AC12
- C9: Android: vibración en API 24–25 y limpieza al deslizar desde recientes (`FrecuHaptics.kt`, `MainActivity.kt`, `VolumePtt.kt`, `LocalHotspot.kt`, `FrecuWifi.kt`)
  - ac: AC13, AC14
- C10: Servicio y tarjeta de la frecu sin trabajo repetido ni cierre por `startForeground` (`FrecuRoomService.kt`, `FrecuMediaSession.kt`)
  - ac: AC15
- C11: Hilo principal libre: repaso de red en su hilo y vibración en iOS (`HotspotNetworkDetector.kt`, `ios/Runner/AppDelegate.swift`)
  - ac: AC16
- C12: Prueba de rendimiento en teléfono, formato y `Podfile.lock` (`integration_test/perf_test.dart`, `test_driver/perf_driver.dart`, `docs/fases.md`, `ios/Podfile.lock`, formato de `test/features/room/data/wind_features_test.dart`)
  - ac: AC5, AC18
- C13: Medición y prueba en el SM-S948B, depende de C1 a C12 y C14 (manual)
  - ac: AC6, AC17
  - depends: C1, C2, C3, C4, C5, C6, C7, C8, C9, C10, C11, C12, C14
- C14: Lo que C4 no abarcó por el límite de 2 módulos: `select` de lo que pintan en la hoja y la tira del audio compartido, y `MediaQuery.paddingOf`/`viewPaddingOf`/`viewInsetsOf` en `FrSheet` (`share_audio_sheet.dart`, `shared_audio_strip.dart`, `fr_sheet.dart`; sus pruebas)
  - ac: AC4

## Riesgos

- R1: El aro con degradado podría no verse igual que el desenfocado. Mitigación: comparar imágenes a varias fracciones de la transición (AC1) y ajustar las paradas hasta quedar dentro de 2/255.
- R2: La medición es en un teléfono de gama alta, y en gama media el raster cuesta de 3 a 5 veces más. Mitigación: la prueba de C12 se repite en cualquier teléfono, y P51 sigue abierto para la gama media.
- R3: Renovar TURN a mitad de la frecu podría perturbar los enlaces vivos. Mitigación: solo lo usan los enlaces nuevos, sin `setConfiguration` sobre los vivos.
- R4: Mover el repaso de `HotspotNetworkDetector` a otro hilo podría crear una carrera con el observador de red de WebRTC. Mitigación: confirmar que sus callbacks aceptan cualquier hilo, y si no, volver a publicar el resultado en el hilo principal.

## Cierre

### Resumen

Los 14 cortes quedaron en develop.

- Rendimiento de la UI (C1–C4, C14):
  - Aro de la onda con un degradado radial en vez de `MaskFilter.blur`.
  - QR de la invitación codificado una vez.
  - Grano del fondo mezclado de antemano.
  - Menos reconstrucciones en la sala, la intro, las hojas y el audio compartido.
- Fiabilidad en Dart (C5–C8):
  - La voz no entra a una frecu de la que ya se salió.
  - TURN se renueva a las 3,5 h.
  - La ruta de audio solo se toca dentro de una frecu.
  - El audio compartido y la ubicación no pasan a la frecu siguiente.
  - El servidor local cierra a quien no envía `join` en 10 s.
- Nativo (C9–C11):
  - Vibración en Android 7.
  - Limpieza al deslizar desde recientes.
  - La tarjeta no se republica sin cambios y la app no se cierra por `startForeground`.
  - El repaso de red va fuera del hilo principal.
  - Vibración en iOS con el micrófono abierto.
- Prueba de rendimiento y formato (C12): `perf_test.dart` y `dart format`.
- Medición en el SM-S948B (C13), en `docs/rendimiento.md`:
  - La onda de inicio a Crear frecu pasó del 37,8 % al 0,9 % de frames por encima de 16 ms.
  - Abrir la frecu, del 5,0 % al 0,2 %.
  - El reposo sigue en 1,8–2,0 ms de raster p90.
  - La prueba a mano de AC17 pasó.

### Desviaciones

- C14 se añadió porque C4 no cabía en el límite de 2 módulos por corte. C13 pasó a depender también de C14.
- AC6 se cumple a medias: la hoja Invitar sigue con raster p50 de 5,8 ms, frente a ≤ 3 ms. Con Impeller, `RepaintBoundary` no guarda el raster y el QR se vuelve a dibujar en cada frame del barrido. Cabe a 120 Hz, y el arreglo queda en P446.
- En C13, `flutter drive` desinstaló la app del teléfono al terminar. Se reinstaló y el usuario volvió a conceder los permisos. El aviso quedó en `docs/fases.md`.
- Al cerrar, develop pasa `flutter analyze` sin avisos y `flutter test` con 1772 pruebas, pero AC18 volvió a fallar.
  - `dart format` cambiaría dos pruebas que entraron en la épica: `fr_details_test.dart` (C3) y `signaling_join_deadline_test.dart` (C8).
  - Se arregla en el cambio aparte `20261202-formato-de-dos-pruebas-de-la-epica-fluidez-fr`.

### Decisiones

- No se limitó la app a 60 Hz ni se congelaron las animaciones de ambiente bajo las hojas: cambian lo que se ve y los decide el usuario.
- La renovación de TURN usa un intervalo fijo de 3,5 h para credenciales de 4 h, sin leer su vida real (P471).
- El brillo `colorDodge` de la onda se mantuvo: con él la onda ya cabe en el presupuesto (raster p90 de 8,3 ms). Su costo aislado no se midió (P448).

### Pendientes

- Pruebas en teléfonos:
  - Android 7 (P445).
  - iPhone, para la vibración con el micrófono abierto (P453).
  - Gama media (P51, P32).
  - Frecu por internet de más de 4 h (P470).
  - Bluetooth tras salir de la frecu (P473).
  - El nombre de otra persona hablando en la tarjeta (P478).
  - Las comprobaciones finas de la tarjeta (P452).
- Mejoras:
  - QR de Invitar en una sola llamada (P446).
  - Pedir el permiso de notificaciones al abrir una frecu si falta (P477).
  - Sintonizador en pausa (P456).
  - Intervalo de TURN según la vida real de las credenciales (P471).
- Archivos largos: P447, P454, P455, P458, P459, P466, P472, P474, P475.
- Duplicados o entradas sin contenido propio que el usuario puede descartar: P449, P451, P460, P461, P462, P463.
