---
kind: epic
follows:
  - 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
---

# Eficiencia, seguridad del Worker y diagnóstico

## Objetivo

Que una frecu abierta gaste menos batería y CPU (sondeos más espaciados, sobre todo con la pantalla apagada, y menos repintados) sin cambiar lo que se ve ni oye; que el Worker no regale credenciales TURN ni plazas a quien no está en la frecu y deje hibernar a la sala; y tener diagnóstico de fallos en release (Firebase Crashlytics, opcional) y pruebas que no chocan con un simulador abierto.

## Fuera de alcance

- Cambiar el aspecto o las animaciones del sistema de diseño Portadora: solo cuándo se repinta, no qué se pinta.
- Asignaciones por tramo en los hilos de audio nativos: descartado por no confirmarse (`ShareAudioPlayer.kt` reutiliza `frames` y `StereoPlayoutDevice.swift` reserva `scratch` una vez).
- Crear el proyecto de Firebase o subir `google-services.json` / `GoogleService-Info.plist`: lo hace el usuario con su cuenta.
- Servidor TURN propio o cambio de proveedor (sigue Cloudflare Realtime TURN).
- Informes de uso o analítica (solo fallos).

## Supuestos

- A1: Hallazgos confirmados en el código (2026-11-17): `voiceLevelInterval` = 100 ms en `voice_level_sampler.dart` y `linkQualityInterval` = 2 s en `link_quality_monitor.dart`, sin pausa por ciclo de vida; `VoiceState` (`voice_provider.dart`) sin `operator ==` y `RoomPage` vigila el estado completo (`ref.watch(voiceNotifierProvider)`); `FrLoop` (`reduced_motion.dart`) deja el `Ticker` corriendo siempre salvo con movimiento reducido; 14 `MaskFilter.blur`; `RoomNotification` refresca cada segundo mientras se comparte audio propio y en Android `FrecuRoomService.RoomContent.from` decodifica la carátula (`BitmapFactory.decodeByteArray`) en cada `show`; `HotspotNetworkDetector.kt` re-escanea cada 5 s (`RESCAN_MS`); `POST /rooms/<id>/turn` solo exige que la sala tenga anfitrión y pide `ttl` 86400; `acceptGuest` cuenta el socket en `MAX_GUESTS` al aceptarlo; el invitado (app y web) manda un `ping` de aplicación con `timestamp` cada 5 s que el Durable Object reenvía al anfitrión (lo despierta); el anfitrión usa ping de protocolo WebSocket (`pingInterval`, ya no despierta); `AppLogger` usa `logger` con su filtro de desarrollo (nada en release); no hay `integration_test/`; 7 archivos no pasan `dart format`.
- A2: El detector de voz de micrófono abierto (`voiceDetected`) y `speakingPeers` también se usan con la pantalla apagada (atenuar el audio compartido y otras apps), así que en segundo plano el sondeo de niveles se espacia, no se apaga. La calidad de enlace (`peerQuality`) solo la usa la interfaz y puede pausarse en segundo plano.
  - impacto: alto
- A3: «Miembro de la frecu» para `/turn` = la IP que hace la petición coincide (por hash) con la de un WebSocket abierto en ese Durable Object (anfitrión vigente, anfitrión que traspasa con su turno, o invitado). Es compatible con las apps instaladas, que piden TURN tras el `welcome` (`_joinVoice` en `room_provider.dart`), es decir, con el socket ya abierto. El invitado web, que hoy lo pide en paralelo al abrir el socket (`call.ts`), pasa a pedirlo tras abrirlo, con un reintento.
  - impacto: alto
- A4: Vida de las credenciales TURN: 4 h por defecto (variable `TURN_TTL_SECONDS` del Worker). Las sesiones medidas duran ~35 min; una frecu de más de 4 h por TURN puede necesitar reconectar (ver R1).
  - impacto: alto
- A5: Límite por IP en `/turn` con el binding de Rate Limiting de Workers (`ratelimits` en `wrangler.toml`), p. ej. 10 por minuto; si no está disponible en la cuenta, un contador en el propio Durable Object de la sala.
- A6: El Durable Object no interpreta el protocolo del invitado salvo para lo que pide esta épica: puede mirar el `type` del primer mensaje (`join`) y responder sola una cadena fija de latido con `setWebSocketAutoResponse`.
- A7: El anfitrión instalado suelta a un invitado tras 60 s sin mensajes (`guestHeartbeatTimeout`), así que los invitados deben seguir enviando al menos un mensaje de aplicación cada ≤ 30 s aunque su latido corto lo conteste el Durable Object.
  - impacto: alto
- A8: Crashlytics con `firebase_core` y `firebase_crashlytics`; el plugin de Gradle `com.google.gms.google-services` y `Firebase.initializeApp` se aplican solo si existe el archivo de configuración, así que sin él compila y arranca con Crashlytics apagado.
  - impacto: alto
- A9: Sin datos personales en los informes: solo tipo de error, pila y versión; sin nombres, códigos de acceso, ids de sala o de participante, IP ni URL (se limpian del mensaje), sin registros (`log`) de `AppLogger` adjuntos y sin identificador de usuario.

## Criterios de aceptación

- AC1: CUANDO la app está en primer plano en una frecu ENTONCES los niveles de voz (`getStats`) se leen como mucho cada 200 ms y la calidad de enlace cada 2 s, y el indicador de quién habla y el detector de voz de micrófono abierto siguen funcionando (sus pruebas siguen verdes).
- AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.
- AC3: CUANDO dos `VoiceState` tienen los mismos valores ENTONCES son iguales (`==` y `hashCode`, comparando conjuntos y mapas por contenido) y asignar uno igual no notifica a quienes lo vigilan.
- AC4: CUANDO cambian los niveles o la calidad sin cambiar lo que muestra la sala ENTONCES la `RoomPage` y la malla no se reconstruyen (prueba que cuenta los `build`), y lo que se ve es igual que antes.
- AC5: CUANDO la sala queda tapada por otra ruta, en un `TickerMode` apagado o con la app en segundo plano ENTONCES los `FrLoop` detienen su `Ticker` y lo reanudan al volver, sin saltos en la animación; las pinturas con `MaskFilter.blur` estáticas quedan detrás de un `RepaintBoundary` que no se repinta con cada tic.
- AC6: CUANDO la notificación de la frecu se refresca (también cada segundo con el audio propio) y la carátula no cambió ENTONCES Dart no reenvía los bytes de la carátula y Android no la vuelve a decodificar; CUANDO cambia ENTONCES se ve la nueva.
- AC7: CUANDO no cambia la red ENTONCES `HotspotNetworkDetector` no re-escanea cada 5 s (escucha el cambio de estado de la zona Wi-Fi y de redes, con un repaso de respaldo de 30 s o más); CUANDO se enciende o apaga la zona Wi-Fi con la frecu abierta ENTONCES la voz sigue igual que hoy.
  - test: manual
- AC8: CUANDO llega `POST /rooms/<id>/turn` desde una IP sin WebSocket abierto en esa sala ENTONCES responde 403 sin pedir credenciales a Cloudflare; CUANDO viene de la IP del anfitrión (también el que toma la frecu en un traspaso) o de un invitado conectado ENTONCES responde 200 con credenciales pedidas con `ttl` corto (A4).
- AC9: CUANDO una misma IP supera el límite de peticiones a `/turn` ENTONCES responde 429 y no pide credenciales a Cloudflare.
- AC10: CUANDO el invitado web entra a una frecu ENTONCES pide TURN después de abrir su socket (con un reintento si recibe 403) y obtiene las credenciales; la app instalada, que pide tras el `welcome`, sigue obteniéndolas sin cambios.
- AC11: CUANDO un socket de invitado no envía un `join` en 10 s ENTONCES el Durable Object lo cierra; los sockets que aún no envían `join` no cuentan para `MAX_GUESTS` (con su propio tope de pendientes para que no se abran sin límite).
- AC12: CUANDO un invitado (app o web) conectado por la nube envía su latido corto ENTONCES lo contesta la auto-respuesta del Durable Object sin despertarlo (no pasa por `webSocketMessage` ni llega al anfitrión) y el invitado sigue notando una caída en el mismo tiempo que hoy; además envía un `ping` de aplicación al anfitrión cada ≤ 30 s para que los anfitriones instalados (60 s) no lo suelten.
- AC13: CUANDO no existen `android/app/google-services.json` ni `ios/Runner/GoogleService-Info.plist` ENTONCES `flutter build apk --debug` y `flutter build ios --no-codesign` compilan y la app arranca con Crashlytics desactivado y sin errores.
- AC14: CUANDO existen esos archivos y la app corre en release ENTONCES los errores no atrapados de Flutter (`FlutterError.onError`) y de plataforma (`PlatformDispatcher.onError`) se informan a Crashlytics sin datos personales (A9); en debug la recolección queda apagada.
- AC15: CUANDO el usuario quiera activar Crashlytics ENTONCES tiene un paso a paso en `docs/plataforma.md` (crear el proyecto, registrar las apps Android e iOS, dónde poner los archivos y cómo comprobarlo), y `docs/tiendas.md` declara los datos de diagnóstico de Play (seguridad de los datos) y App Store (etiqueta de privacidad) por Crashlytics.
  - test: manual
- AC16: CUANDO el puerto 47800 del equipo está ocupado (p. ej. un simulador con una frecu abierta) ENTONCES `flutter test` pasa entero: ninguna prueba abre el 47800 real (usan puerto efímero `0`).
- AC17: CUANDO se ejecuta `flutter test integration_test` en un simulador o emulador ENTONCES una prueba de integración arranca la app real y llega a su primera pantalla; el cómo correrla queda en `docs/fases.md`.
  - test: manual
- AC18: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed lib test` ENTONCES no hay cambios pendientes.
- AC19: CUANDO se prueba en dos teléfonos reales una frecu de 30 min con la pantalla apagada (y otra con audio compartido) ENTONCES el consumo de batería baja frente a develop actual, la voz, el indicador de quién habla, el micrófono abierto, la atenuación y la notificación siguen bien, y una frecu por internet obtiene TURN (anfitrión, invitado app e invitado web).
  - test: manual

## Diseño

- Sondeo: `VoiceLevelSampler` y `LinkQualityMonitor` aceptan un modo `foreground`/`background` (intervalo según el modo); `VoiceRepository` expone cómo cambiarlo y la capa de presentación lo llama desde el `AppLifecycleListener` que ya usa la frecu en `room_provider.dart`.
- Repintados: `VoiceState` con `==`/`hashCode` (`setEquals`/`mapEquals`) o Freezed 3; `RoomPage` y sus hijos con `select` de lo que pintan; `FrLoop` respeta `TickerMode.of` y el ciclo de vida.
- Notificación: el lado Dart manda la carátula solo cuando cambia (o una clave), y `FrecuRoomService` guarda el `Bitmap` decodificado por clave.
- Worker: el Durable Object guarda el hash de IP en el `Attachment` de cada socket (anfitrión e invitado); `index.ts` pasa el `POST /turn` al Durable Object, que comprueba la pertenencia y el límite antes de llamar a `turnCredentials(env, ttl)`. El invitado queda `pending` hasta su primer mensaje `join` (con `alarm` para el plazo de 10 s). Latido: `setWebSocketAutoResponse` con una cadena fija nueva (p. ej. `{"type":"beat"}` → `{"type":"beat_ack"}`), documentada en `docs/protocolo.md`; el `ping` con `timestamp` se espacia a ≤ 30 s.
- Crashlytics: `bootstrap.dart` inicializa Firebase solo si hay configuración; un `CrashReporter` en `lib/core/logging/` limpia mensajes y lo usa `bootstrap`.

## Cortes

- C1: Sondeo de voz y calidad según el ciclo de vida (`voice_level_sampler.dart`, `link_quality_monitor.dart`, `voice_repository_impl.dart`, contrato en `domain/repositories/voice_repository.dart`, llamada desde el ciclo de vida de `room_provider.dart`; sus pruebas)
  - ac: AC1, AC2
- C2: Menos repintados en la sala sin cambiar el diseño (`VoiceState` con igualdad en `voice_provider.dart`, `select` en `room_page.dart` y la malla `room_mesh*.dart`, `FrLoop` en `reduced_motion.dart` con `TickerMode` y ciclo de vida, `RepaintBoundary` de los `MaskFilter.blur` de la sala, `ptt_core*.dart` formateado; pruebas de conteo de `build`)
  - ac: AC3, AC4, AC5
- C3: Notificación sin redecodificar la carátula y vigía de zona Wi-Fi por eventos en Android (`room_notification.dart`, `foreground_service_datasource.dart`, `FrecuRoomService.kt`, `HotspotNetworkDetector.kt`; pruebas de `room_notification_test.dart`)
  - ac: AC6, AC7
- C4: TURN solo para miembros, con vida corta y límite por IP (`cloud/src/index.ts`, `cloud/src/turn.ts`, `cloud/src/room.ts`, `cloud/wrangler.toml`, `cloud/guest/call.ts`, pruebas en `cloud/test/`, `docs/protocolo.md` y `cloud/README.md` con el corte de compatibilidad)
  - ac: AC8, AC9, AC10
- C5: Plazas solo tras el `join` y latido de invitados con auto-respuesta, depende de C4 (`cloud/src/room.ts`, `cloud/guest/session.ts`, `signaling_client_datasource.dart`, `network_constants.dart`, `signaling_message.dart` si hace falta el latido nuevo, pruebas en `cloud/test/` y `test/`, `docs/protocolo.md`)
  - ac: AC11, AC12
  - depends: C4
- C6: Firebase Crashlytics opcional y sin datos personales: reportero en Dart (`pubspec.yaml`, `lib/core/logging/`, `bootstrap.dart` y su prueba)
  - ac: AC13, AC14
- C7: Pruebas con puerto efímero y formato al día (`signalingPort: 0` o `port: 0` en `room_repository_test.dart`, `host_rivalry_test.dart`, `room_handover_test.dart`, `room_reconnect_test.dart`, `host_failover_test.dart`, `background_reconnect_test.dart`, `host_silence_test.dart`, `room_session_test.dart` y las demás que abran el servidor; `dart format` de `app_router.dart`, `permissions_page.dart`, `permissions_step.dart` y `permissions_step_test.dart`)
  - ac: AC16, AC18
- C8: Prueba de integración mínima que arranca la app, depende de C6 (`integration_test/app_test.dart`, `integration_test` en `dev_dependencies` de `pubspec.yaml`, instrucciones en `docs/fases.md`)
  - ac: AC17
  - depends: C6
- C9: Prueba en teléfonos reales de batería, voz, notificación y TURN (manual), depende de C1, C2, C3, C4, C5, C6, C10, C11 y C12
  - ac: AC19
  - depends: C1, C2, C3, C4, C5, C6, C10, C11, C12
- C10: Configuración Android opcional de Firebase, depende de C6 (plugins `com.google.gms.google-services` 4.6.0 y `com.google.firebase.crashlytics` 3.0.8 con `apply false` en `android/settings.gradle.kts` y aplicados en `android/app/build.gradle.kts` solo si existe `android/app/google-services.json`; meta-data `firebase_crashlytics_collection_enabled=false` en `android/app/src/main/AndroidManifest.xml`; `.gitignore` de `google-services.json` y `GoogleService-Info.plist`)
  - ac: AC13, AC14
  - depends: C6
- C11: Configuración iOS opcional de Firebase, depende de C6 (fase Run Script en `ios/Runner.xcodeproj/project.pbxproj` que copia `ios/Runner/GoogleService-Info.plist` al paquete solo si existe, `FirebaseCrashlyticsCollectionEnabled=NO` en `ios/Runner/Info.plist`, `ios/Podfile.lock` tras `pod install`; `flutter build ios --no-codesign` sin configuración)
  - ac: AC13, AC14
  - depends: C6
- C12: Paso a paso de Firebase en `docs/plataforma.md` y declaraciones de datos de diagnóstico en `docs/tiendas.md`, depende de C10 y C11
  - ac: AC15
  - depends: C10, C11

## Riesgos

- R1: Credenciales de 4 h pueden vencer en una frecu muy larga por TURN — la vida se ajusta con `TURN_TTL_SECONDS`; queda anotado como pendiente renovarlas al reconectar.
- R2: Si la IP del socket y la del `POST /turn` difieren (IPv4/IPv6, NAT de operador con varias salidas) el miembro recibe 403 y se queda solo con STUN — la app ya cae a STUN público; se registra la tasa de 403 en el Worker para revisarla.
- R3: Un anfitrión instalado antiguo con invitados nuevos: el `ping` de aplicación cada ≤ 30 s mantiene el plazo de 60 s (A7).
- R4: Agregar Firebase cambia el `Podfile`/Gradle y puede romper la compilación sin configuración — AC13 lo exige en ambos sistemas.

## Cierre

### Resumen

- C1–C3: la sala gasta menos en primer y segundo plano:
  - el sondeo de voz y de calidad sigue el ciclo de vida;
  - `VoiceState` tiene igualdad y la sala usa `select`, con menos `build`;
  - `FrLoop` se para cuando la sala no se ve;
  - la tarjeta no reenvía ni vuelve a decodificar la carátula;
  - la zona Wi-Fi se vigila por eventos, con un repaso de respaldo de 30 s.
- C4–C5, en el Worker:
  - TURN solo para miembros, con vida corta y límite por IP;
  - plazas solo tras el `join`;
  - latido de invitados contestado por la auto-respuesta del Durable Object.
  - Está desplegado en producción (versión 2e9b4cd7).
- C6, C10–C12: Crashlytics opcional y sin datos personales, con la configuración de Android e iOS que solo se activa si existen los archivos, y su paso a paso en `docs/plataforma.md` y `docs/tiendas.md`.
- C7–C8: las pruebas usan puerto efímero, el formato está al día y hay una prueba de integración mínima que arranca la app.
- C9: probado en el SM-S948B frente a 8c3f412.
  - Con 30 min de pantalla apagada, Frecu gasta −85 % de CPU y −48 % de carga.
  - Con audio compartido la carga queda igual.
  - TURN funciona con relé forzado para el anfitrión, el invitado de app y el invitado web.
  - La voz, el indicador, el micrófono abierto, la atenuación y la tarjeta funcionan con la pantalla encendida y apagada.
  - Los detalles están en `docs/rendimiento.md`.

### Desviaciones

- AC19 se probó con un solo teléfono real. El simulador iOS y el invitado web hicieron de segundo participante.
- La corrida con audio compartido duró 10 min con cada versión.
- Con audio compartido la batería no bajó: la caída de carga fue igual, y el CPU de Frecu fue más alto con develop (P486).

### Decisiones

- La épica se cierra con AC19 medido y documentado, aunque con audio compartido la batería solo empata. La diferencia de CPU se investiga aparte (P486), porque C9 no incluía arreglar fallos.

### Pendientes

- Pruebas que necesitan dos teléfonos reales o un iPhone real, o encender y apagar la zona Wi-Fi con la frecu abierta: P379, P380, P403, P406, P408, P409, P410.
- Hallazgos de C9:
  - P483: el enlace con la web cae 10 s con la pantalla apagada y el relé forzado.
  - P484: iOS pide `captureEvent` cada 2 s sin tenerlo.
  - P485: la atenuación en Abierto tarda hasta 5 s en soltarse.
  - P486: más CPU con audio compartido.
