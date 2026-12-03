---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C5
---

# La voz no entra tras salir y TURN se renueva (`room_provider.dart`, `peer_connection_datasource.dart`, `turn_credentials_datasource.dart` si hace falta, `voice_repository_impl.dart` y el contrato `voice_repository.dart` solo para los `iceServers`; sus pruebas)

## Objetivo

Que salir de una frecu, o entrar a otra, mientras la voz aún se prepara no deje el micrófono capturado sin frecu ni rompa los enlaces de la frecu nueva, y que una frecu por internet larga no se quede sin TURN cuando sus credenciales vencen a las 4 h.

## Fuera de alcance

- Rehacer o reconfigurar (`setConfiguration`) los enlaces vivos al renovar TURN: siguen con las credenciales con las que se crearon.
- Cambiar la vida de las credenciales o el Worker (`cloud/`), y P430 (403 de TURN en el anfitrión iOS).
- Esperar las credenciales nuevas antes de rehacer los enlaces al reconectar: la renovación por `welcome` sirve a los enlaces que se creen después.
- La ruta de audio de `voice_repository_impl.dart` (corte C6).
- `turn_credentials_datasource.dart`: no hace falta tocarlo (`fetch` nunca falla y una prueba lo puede sustituir).

## Supuestos

- A1: Confirmado en el código (develop 479917e): `_joinVoice` lee `localParticipantId` antes de esperar `fetch` (hasta 3 plazos de 5 s) y llama a `_joinMesh` sin comprobar la frecu; tras `leaveMesh`, `joinMesh(idViejo)` vuelve a fijar el id, llama a `attach` (cierra los enlaces de otra frecu) e `initializeAudio` (captura el micrófono). El arreglo va en `RoomNotifier`: `VoiceRepositoryImpl.joinMesh` no distingue «aún no entró» de «ya salió».
  - impacto: alto
- A2: Confirmado: el `whenComplete` de `prepareMedia` completa el `_mediaSettled` del campo, que tras `reset()` es el de la frecu siguiente, y sus enlaces dejan de esperar a su micrófono (se negocian solo para escuchar).
- A3: Cada `welcome` deja el repositorio de la frecu en `RoomStatus.connected` (solo `_onWelcome` lo fija) y `watchStatus` empieza con el estado actual: tras ese primero, cada `connected` es un `welcome` (reconexión o toma de la frecu).
  - impacto: alto
- A4: Una renovación que no trae TURN (`fetch` devolvió solo el STUN público por un fallo) no reemplaza las credenciales que había; se reintenta en el siguiente `welcome` o a las 3,5 h siguientes.
- A5: Los enlaces nuevos usan `PeerConnectionDataSource.iceServers` al crearse (reconexión, `_relink`, quien llega, la toma de la frecu), así que basta con cambiar esa lista y `_iceServers` del repositorio de voz.
- A6: El reloj falso de las pruebas es el de `testWidgets` (`tester.pump` con una duración); `fake_async` no es dependencia directa y no se añade.

## Criterios de aceptación

- AC7: CUANDO se sale de una frecu por internet, o se entra a otra, mientras se piden las credenciales TURN ENTONCES la voz no entra a la malla con el id viejo, no captura el micrófono y no cierra los enlaces de la frecu nueva (prueba con credenciales que llegan tarde).
- AC8: CUANDO se sale de una frecu con `getUserMedia` pendiente y se entra a otra ENTONCES los enlaces de la nueva esperan a su propio micrófono (prueba con medios que tardan).
- AC9: CUANDO una frecu por internet cumple 3,5 h, o llega un `welcome` por internet, ENTONCES se piden credenciales TURN nuevas y los enlaces nuevos (reconexión, alguien que llega, la toma de la frecu) las usan sin rehacer los vivos (prueba con reloj falso).

## Diseño

- `PeerConnectionDataSource.prepareMedia` guarda en una variable local el `_mediaSettled` de su frecu antes de esperar y completa ese, no el del campo.
- `RoomNotifier` lleva un contador `_voiceSession` que suben `_joinVoice` (al empezar) y `_leaveVoice`. Tras esperar `fetch`, y tras `watchParticipants().first` en `_joinMesh`, sale si `!ref.mounted` o el contador cambió, y relee `rooms.localParticipantId` antes de llamar a `joinMesh`.
- Renovación de TURN en `RoomNotifier`, solo en frecus por internet y tras la primera entrada de la voz: un `Timer.periodic` de `turnRenewalInterval` (3,5 h) y una suscripción a `rooms.watchStatus().skip(1)` que renueva en cada `connected`. Renovar = `fetch(internetId)`; si sigue la misma sesión y la respuesta trae algún `turn:`/`turns:`, `voice.useIceServers(servers)`. `_leaveVoice`, la siguiente `_joinVoice` y `onDispose` cancelan el temporizador y la suscripción. Errores con `AppLogger.w`.
- Contrato: `void useIceServers(List<IceServer> iceServers)` en `VoiceRepository`. `VoiceRepositoryImpl` cambia `_iceServers` y `_peerConnection.iceServers` solo dentro de una malla y con una lista no vacía, sin cerrar ni reconfigurar enlaces; `joinMesh` reutiliza el mismo paso a mapas.

## Archivos

- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — `prepareMedia` completa la espera de su propia frecu
- modificar lib/features/room/presentation/providers/room_provider.dart — sesión de voz comprobada tras cada espera y renovación de TURN
- modificar lib/features/room/domain/repositories/voice_repository.dart — contrato `useIceServers`
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — implementa `useIceServers` para los enlaces nuevos
- crear test/features/room/data/media_settled_test.dart — los enlaces de la frecu nueva esperan a su micrófono
- crear test/features/room/presentation/voice_join_race_test.dart — salir o cambiar de frecu con TURN pendiente no une la voz con el id viejo
- crear test/features/room/data/turn_renewal_voice_test.dart — las credenciales nuevas sirven a los enlaces nuevos sin tocar los vivos
- crear test/features/room/presentation/turn_renewal_test.dart — renovación a las 3,5 h y en cada `welcome` con reloj falso

## Tareas

- [x] T1: La espera del micrófono es la de su frecu
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/media_settled_test.dart
  - ac: AC8
  - verify: flutter test test/features/room/data/media_settled_test.dart test/features/room/data/peer_connection_datasource_test.dart
- [ ] T2: La voz no entra a la malla tras salir o cambiar de frecu
  - files: lib/features/room/presentation/providers/room_provider.dart, test/features/room/presentation/voice_join_race_test.dart
  - ac: AC7
  - verify: flutter test test/features/room/presentation/voice_join_race_test.dart test/features/room/presentation/voice_polling_lifecycle_test.dart
- [ ] T3: Renovación de las credenciales TURN para los enlaces nuevos
  - files: lib/features/room/domain/repositories/voice_repository.dart, lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/presentation/providers/room_provider.dart, test/features/room/data/turn_renewal_voice_test.dart, test/features/room/presentation/turn_renewal_test.dart
  - ac: AC9
  - verify: flutter test test/features/room

## Riesgos

- R1: Los enlaces que se rehacen en el instante del `welcome` usan aún las credenciales anteriores — el temporizador periódico garantiza que nunca tienen más de 3,5 h, y los reintentos de enlace caído toman las nuevas.
- R2: Un temporizador de 3,5 h pendiente al final de una prueba de widgets hace fallar la prueba — solo se arma con voz, id local y frecu por internet, y `onDispose` lo cancela; se corre la suite completa.
- R3: El doble `FakeVoice` de `VoiceRepository` lanza en `useIceServers` — la llamada va en `try`/`catch` con registro.
