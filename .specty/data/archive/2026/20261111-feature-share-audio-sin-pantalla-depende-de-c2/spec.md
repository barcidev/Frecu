---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C4
---

# Feature `share_audio` sin pantalla, depende de C2 y C3 (dominio con `AudioShare`, `ShareAudioRepository` y `sharedAudioVolume`; canal de captura, receptor que envuelve el canal nativo y repositorio con una a la vez, reconexión y volumen; sus pruebas y `docs/audio.md`)

## Objetivo

La frecu sabe compartir el audio del teléfono y oírlo, sin pantalla todavía: quien comparte pide el permiso, avisa con `share_audio` y abre un enlace de música aparte hacia cada persona; quien lo oye responde, lo escucha con su volumen, que entra en 1 s y baja al 25 % mientras alguien habla. Es la base que consume la pantalla (C5), sobre el protocolo (C2) y el canal nativo `frecu/share_audio` (C3 en Android, C6 en iOS).

## Fuera de alcance

- La pantalla: provider de presentación, hoja, franjas, botón de la cabecera, isla, malla, notificación y textos (C5).
- Lo nativo del canal (C3 en Android, C6 en iOS) y el protocolo y su arbitraje en el anfitrión (C2).
- Sumar `mediaProjection` al servicio en primer plano: lo hace lo nativo dentro de `start` y `stop` (C3).
- Reenviar el audio compartido en frecus mezcladas (red de Frecu con invitados por internet).
- Bajar el audio en el teléfono de quien comparte mientras alguien habla.

## Supuestos

- A1: El canal sigue el contrato de C3 y C6 (`docs/plataforma.md` en C3 y `docs/audio.md`): un solo MethodChannel `frecu/share_audio` y un solo EventChannel `frecu/share_audio/events` para envío y recepción; `addIce` y `closePeer` sirven para los dos lados; `stop` no emite `stopped`.
  - impacto: alto
- A2: El anfitrión entrega en orden lo que envía un mismo socket: quien recibe ve el `share_audio` antes que el `share_offer` de esa persona.
- A3: Quien vuelve a la frecu con otro id recibe un `peer_joined` en los demás teléfonos, así que quien comparte le ofrece de nuevo; con su mismo id, quien comparte lo trata con su propio `welcome` (reenvía `share_audio` y vuelve a ofrecer a todos).
- A4: Los STUN y TURN del audio compartido son los de la voz (`PeerConnectionDataSource.iceServers`), ya en forma de mapas `{urls, username?, credential?}`.
- A5: El repositorio existe mientras dura la frecu: lo crea su provider `keepAlive` y C5 lo lee al entrar a la frecu. Si un `share_audio` llegó antes, el primer `share_offer` de quien comparte basta para oírlo.
  - impacto: alto

## Criterios de aceptación

- AC6: CUANDO alguien empieza a compartir ENTONCES envía `share_audio` con `active: true`, y el anfitrión lo reparte a los demás con su id. CUANDO otra persona ya comparte ENTONCES el anfitrión no lo reparte, y le devuelve a quien lo pidió el `share_audio` de quien comparte. Quien lo pidió detiene su captura y ve la hoja ocupada.
- AC7: CUANDO alguien comparte ENTONCES abre hacia cada persona de la frecu un enlace WebRTC aparte del de la voz, con `share_offer`, `share_answer` y `share_ice`. Su oferta y la respuesta llevan en el `a=fmtp` de Opus `stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000` y `useinbandfec=1`. La voz conserva su enlace, su Opus a 48 kbps y su PTT o micrófono abierto sin cambios. Quien llega mientras se comparte recibe su propia oferta.
- AC11: CUANDO quien escucha mueve el volumen o silencia el audio compartido ENTONCES solo cambia ese audio en su teléfono: las voces no cambian, no se envía nada y nadie recibe aviso. Con el audio silenciado, el deslizador marca 0 y el botón dice «Activar».
- AC12: CUANDO alguien habla (PTT o voz detectada en micrófono abierto, propia o de otra persona) mientras se comparte audio ENTONCES ese audio baja al 25 % de su volumen en cada teléfono que lo oye y vuelve al terminar la voz. La franja de quien comparte dice «Baja mientras alguien habla».
- AC14: CUANDO quien comparte toca «Detener», el botón «Detener» de la notificación o el aviso de Android ENTONCES el audio compartido se detiene. También se detiene cuando esa persona sale o cuando se cierra la frecu. Al detenerse se cierran los enlaces del audio compartido, se envía `share_audio` con `active: false`, el servicio deja el tipo `mediaProjection` y las franjas desaparecen en todos los teléfonos. CUANDO quien comparte deja la frecu sin avisar (`peer_left`) ENTONCES los demás quitan su audio compartido igual.
- AC15: CUANDO la frecu de quien comparte se pone a reconectar ENTONCES deja de enviar el audio compartido (pista desactivada). CUANDO vuelve ENTONCES reanuda el envío sin pedir permiso otra vez. Si se le acaba la reconexión, se detiene como en AC14.

## Diseño

- **Alcance de los criterios.** Este corte comprueba el lado de Dart: lo que se envía por la señalización y lo que se pide al canal nativo, con fakes del canal y de la señalización. Lo que se ve («hoja ocupada», deslizador, «Activar», franjas, «Baja mientras alguien habla») es de C5, que lo lee de `watchShare` y de su propio estado de volumen. El tipo `mediaProjection` del servicio lo deja lo nativo en `stop`.
- **Dominio (`lib/features/share_audio/domain/`, Dart puro).**
  - `entities/audio_share.dart`: `AudioShare` (Freezed `abstract`) con `sharerId`, `mine` y `startedAt`: quién comparte en la frecu, si es este teléfono y desde cuándo (reloj local).
  - `repositories/share_audio_repository.dart`: `ShareAudioRepository` con `isSupported()`, `watchShare()` (`Stream<AudioShare?>`, empieza con el actual), `watchLevel()` (nivel de la captura propia), `watchListeners()` (cuántas personas respondieron a la oferta propia), `start()` (`Result<void>`: `Failure.permissionDenied(permission: 'mediaProjection')` si se canceló; `Failure.audio` si no se admite, si otra persona ya comparte o si no se pudo), `stop()`, `setVolume(double)` y `setMuted({required bool muted})`.
  - `usecases/shared_audio_volume.dart`: `sharedAudioDuck = 0.25`, `sharedAudioFadeIn = 1 s`, `sharedAudioVolume(volume, muted:, someoneSpeaking:)` = `muted ? 0 : clamp(volume) × (someoneSpeaking ? 0.25 : 1)` y `fadeIn(elapsed, {over})`, lineal de 0 a 1 en `over`.
- **Canal (`data/datasources/share_audio_channel.dart`).** `ShareAudioChannel` envuelve `frecu/share_audio` y una sola suscripción a `frecu/share_audio/events`, compartida por los dos lados; en pruebas recibe `invoke` y `events` falsos. Los eventos se leen como `ShareAudioEvent` (Freezed `sealed`, `data/models/share_audio_event.dart`): `ice(peerId, candidate, sdpMid, sdpMLineIndex)`, `level(value)` y `stopped()`; un `type` desconocido se descarta.
  - `ShareAudioCaptureDataSource` (envío): `supported()` (falso si falla el canal), `start()`, `createOffer(peerId, iceServers)`, `setLocalOffer`, `setRemoteAnswer`, `setSending({enabled})`, `stop()`, `addIce`, `closePeer`.
  - `SharedAudioReceiverDataSource` (recepción): `createAnswer(peerId, sdp, iceServers)`, `setLocalAnswer`, `setVolume`, `addIce`, `closePeer`.
- **Repositorio (`data/repositories/share_audio_repository_impl.dart`).** Recibe los dos datasources, los eventos del canal, la señalización (`SignalingClientDataSource`), `RoomRepository` (id propio, participantes y estado), `VoiceRepository` (quién habla) y los `iceServers` de la voz.
  - **Compartir.** `start` pide `capture.start()`; con permiso marca `AudioShare(mine: true)`, envía `share_audio` `active: true` y ofrece a cada participante: `createOffer` → `tuneOpusMusic` → `setLocalOffer` → `share_offer`. Con `share_answer` llama a `setRemoteAnswer`; los `share_ice` que llegan antes de la respuesta esperan a que se ponga. Cada evento `ice` sale como `share_ice` a su `peerId`.
  - **Quien llega** (`peer_joined`): quien comparte le reenvía su `share_audio` y le ofrece.
  - **Una a la vez.** Si mientras comparte llega el `share_audio` `active: true` de otra persona (la respuesta del anfitrión), detiene la captura sin enviar `active: false` y pasa a oír a esa persona. `start` con otra persona compartiendo falla sin pedir permiso.
  - **Oír.** Con `share_audio` `active: true` de otra persona, la marca como quien comparte. Con su `share_offer` (o el de cualquiera si nadie comparte), `createAnswer` → `tuneOpusMusic` → `setLocalAnswer` → `share_answer`; los `share_ice` que llegan mientras tanto esperan. Las ofertas de quien no es quien comparte se ignoran (alguien que el anfitrión rechazó).
  - **Volumen.** Mientras se oye a otra persona, `receiver.setVolume(sharedAudioVolume(volumen, silenciado, alguienHabla) × fadeIn(t))`, con `t` desde el enlace nuevo, en pasos de 50 ms durante 1 s. «Alguien habla»: `watchSpeakingPeers` no vacío, o la voz propia (`watchIsTalking` en PTT, `watchVoiceDetected` en micrófono abierto). `setVolume` y `setMuted` no envían nada.
  - **Detener.** `stop()` o el evento `stopped`: `capture.stop()` (cierra los enlaces de envío y lo nativo deja `mediaProjection`), `share_audio` `active: false` si hay conexión y `watchShare` vuelve a nulo. Quien oye, con el `active: false` o el `peer_left` de quien comparte, cierra su enlace (`closePeer`) y vuelve a nulo. `room_closed`, el estado `closed` o `idle` (salir, se acabó la reconexión) detienen todo.
  - **Reconexión.** Con el estado `reconnecting`, quien comparte llama a `setSending(false)`. Con su `welcome` (vuelve, también tras un traspaso), `setSending(true)`, reenvía `share_audio` `active: true` (P213: así un anfitrión nuevo sabe quién comparte) y vuelve a ofrecer a cada participante, sin pedir permiso. Quien oye, con su `welcome`, conserva a quien comparte si sigue en la lista y vuelve con su mismo id; si no, lo quita y cierra su enlace.
- **Provider (`presentation/providers/share_audio_repository_provider.dart`).** `@Riverpod(keepAlive: true) shareAudioRepository`, como `locationRepository`. Lee los `iceServers` de la voz de un provider nuevo `peerConnectionDataSource` en `voice_provider.dart`, que `voiceRepository` pasa a usar (mismo objeto).

## Archivos

- crear lib/features/share_audio/domain/entities/audio_share.dart — entidad `AudioShare`.
- crear lib/features/share_audio/domain/entities/audio_share.freezed.dart — generado por build_runner.
- crear lib/features/share_audio/domain/repositories/share_audio_repository.dart — contrato `ShareAudioRepository`.
- crear lib/features/share_audio/domain/usecases/shared_audio_volume.dart — `sharedAudioVolume` y `fadeIn`, puras.
- crear test/features/share_audio/domain/shared_audio_volume_test.dart — regla del volumen y entrada suave (AC11, AC12).
- crear lib/features/share_audio/data/models/share_audio_event.dart — eventos del canal.
- crear lib/features/share_audio/data/models/share_audio_event.freezed.dart — generado por build_runner.
- crear lib/features/share_audio/data/datasources/share_audio_channel.dart — canal y eventos compartidos.
- crear lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart — métodos de envío.
- crear lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart — métodos de recepción.
- crear test/features/share_audio/data/share_audio_channel_test.dart — métodos, argumentos y eventos del contrato (AC7, AC14).
- crear lib/features/share_audio/data/repositories/share_audio_repository_impl.dart — repositorio.
- crear test/features/share_audio/data/share_audio_sender_test.dart — compartir, una a la vez, detener y reconexión (AC6, AC7, AC14, AC15).
- crear test/features/share_audio/data/share_audio_listener_test.dart — oír, volumen, bajar al hablar y quitarlo (AC7, AC11, AC12, AC14).
- crear lib/features/share_audio/presentation/providers/share_audio_repository_provider.dart — provider del repositorio.
- crear lib/features/share_audio/presentation/providers/share_audio_repository_provider.g.dart — generado por build_runner.
- modificar lib/features/room/presentation/providers/voice_provider.dart — provider `peerConnectionDataSource`, para compartir los `iceServers` de la voz.
- modificar lib/features/room/presentation/providers/voice_provider.g.dart — generado por build_runner.
- modificar docs/audio.md — audio compartido en Dart: repositorio, volumen, una a la vez y reconexión.

## Tareas

- [x] T1: Dominio: `AudioShare`, `ShareAudioRepository` y la regla del volumen
  - files: lib/features/share_audio/domain/entities/audio_share.dart, lib/features/share_audio/domain/entities/audio_share.freezed.dart, lib/features/share_audio/domain/repositories/share_audio_repository.dart, lib/features/share_audio/domain/usecases/shared_audio_volume.dart, test/features/share_audio/domain/shared_audio_volume_test.dart
  - ac: AC11, AC12
  - verify: flutter test test/features/share_audio/domain/shared_audio_volume_test.dart
- [x] T2: Canal `frecu/share_audio`: captura y receptor
  - files: lib/features/share_audio/data/models/share_audio_event.dart, lib/features/share_audio/data/models/share_audio_event.freezed.dart, lib/features/share_audio/data/datasources/share_audio_channel.dart, lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart, lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart, test/features/share_audio/data/share_audio_channel_test.dart
  - ac: AC7, AC14
  - verify: flutter test test/features/share_audio/data/share_audio_channel_test.dart
- [x] T3: Repositorio: compartir, una a la vez, detener y reconexión
  - files: lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, test/features/share_audio/data/share_audio_sender_test.dart
  - ac: AC6, AC7, AC14, AC15
  - verify: flutter test test/features/share_audio/data/share_audio_sender_test.dart
- [x] T4: Repositorio: oír, volumen y bajar mientras alguien habla
  - files: lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, test/features/share_audio/data/share_audio_listener_test.dart
  - ac: AC7, AC11, AC12, AC14
  - verify: flutter test test/features/share_audio/data/share_audio_listener_test.dart test/features/share_audio/data/share_audio_sender_test.dart
- [x] T5: Provider del repositorio y `docs/audio.md`
  - files: lib/features/share_audio/presentation/providers/share_audio_repository_provider.dart, lib/features/share_audio/presentation/providers/share_audio_repository_provider.g.dart, lib/features/room/presentation/providers/voice_provider.dart, lib/features/room/presentation/providers/voice_provider.g.dart, docs/audio.md
  - ac: AC7, AC12
  - verify: flutter analyze

## Riesgos

- R1: Si el repositorio se crea tarde (A5), un teléfono podría perderse el `share_audio` o la oferta de quien llega. Mitigación: provider `keepAlive`, aceptar la oferta si nadie comparte, y C5 lo lee al entrar a la frecu.
- R2: Volver a ofrecer a todos tras cada `welcome` corta un instante el audio de quien ya lo oía. Se acepta: la reconexión ya corta.
- R3: Si C3 cambia el contrato del canal antes de fusionarse, hay que ajustar los datasources. Se revisa `docs/plataforma.md` al cerrar.
- R4: Las pruebas de la frecu usan el puerto 47800: si una frecu sigue abierta en un simulador iOS, fallan sin que sea por este cambio.

## Cierre

### Resumen

Nueva feature `lib/features/share_audio/` sin pantalla. Dominio: `AudioShare`, `ShareAudioRepository` y las reglas puras `sharedAudioVolume` (0 silenciado, 25 % mientras alguien habla) y `fadeIn` (1 s). Data: `ShareAudioChannel` con una sola suscripción a los eventos, `ShareAudioCaptureDataSource`, `SharedAudioReceiverDataSource` y `ShareAudioRepositoryImpl`, que comparte (`share_audio` y una oferta de música por persona, también a quien llega), arbitra una a la vez del lado del cliente, detiene (`stop`, `stopped`, cierre, `peer_left`), reacciona a la reconexión (`setSending` y reenvío de `share_audio` al volver, P213) y aplica el volumen en quien oye. Provider `shareAudioRepository` y `peerConnectionDataSource` en `voice_provider.dart` para compartir los STUN y TURN de la voz. Documentado en `docs/audio.md` y `docs/dominio.md`.

### Desviaciones

- Se añadió `ShareAudioChannel` (`share_audio_channel.dart`) y el modelo `ShareAudioEvent`: los dos lados comparten un EventChannel, y dos suscripciones nativas se pisarían.
- Las pruebas del repositorio comparten sus fakes en `test/features/share_audio/data/share_audio_fakes.dart`.
- `ShareAudioRepository` suma `watchListeners()` (quienes respondieron a la oferta propia), para el «4 personas» de la franja de C5.

### Decisiones

- `start` devuelve `Failure.permissionDenied(permission: 'mediaProjection')` cuando lo nativo responde `false` (cancelado o no se pudo, según C3); `Failure.audio(message: 'busy' | 'unsupported')` si otra persona comparte o no se admite, y `Failure.network()` sin conexión.
- Quien recibe el `share_audio` `active: true` de otra persona mientras comparte deja de captar sin enviar `active: false` (el anfitrión ya no lo tiene como quien comparte).
- Quien oye acepta la oferta de cualquiera si nadie comparte (se perdió el `share_audio`) e ignora la de quien no es quien comparte.
- Tras su `welcome`, quien comparte cierra y vuelve a ofrecer a todos; quien oye conserva el audio solo si vuelve con su mismo id y quien comparte sigue en la lista.
- La entrada suave empieza al poner la respuesta y sube en pasos de 50 ms; la bajada al hablar es inmediata.
- `share_audio_repository_impl.dart` queda en ~480 líneas: los lados de envío y de recepción comparten la cola de candidatos y el estado de quien comparte. Si crece, se puede partir en envío y recepción con un estado común.

### Pendientes

- C5 debe leer `shareAudioRepositoryProvider` al entrar a la frecu (no solo al abrir la hoja) para no perderse el `share_audio` ni la oferta de quien llega.
- Probar en teléfonos reales: compartir desde el Samsung y oír en otro Android y en un iPhone, la reconexión y el traspaso de anfitrión mientras se comparte.
