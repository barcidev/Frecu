---
kind: standard
---

# Quien se reconecta conserva su lugar en la sucesión

## Objetivo

Hoy, quien pierde el socket con el anfitrión y se reconecta de forma normal vuelve con un id nuevo, al final de la sucesión. Con este cambio, el anfitrión le guarda el lugar unos 30 s, que es lo que dura la reconexión del cliente. Mientras tanto, la persona sigue en la lista y en su puesto, sin `peer_left`. Al volver con su id, recupera su puesto y solo se rehacen sus enlaces de voz caídos.

## Fuera de alcance

- Guardar el lugar más de 30 s, o hasta que se cierre la frecu.
- Reinicio de ICE en los enlaces que siguen vivos.
- El lugar del anfitrión: su caída sigue el plan de caída de siempre.
- La interfaz: no se muestra un estado «reconectando» de otra persona en la lista.

## Supuestos

- A1: el lugar se devuelve solo a un `join` con ese `peerId`, el código correcto y el mismo `displayName`. Cualquier otro `join` recibe un id nuevo, como hoy.
  - impacto: alto
- A2: salir de la frecu a propósito no debe dejar a la persona 30 s en la lista. Por eso el invitado avisa con un mensaje nuevo, `leave` (cliente → anfitrión), antes de cerrar el socket, y el anfitrión lo saca al instante. El mensaje es aditivo: si una app anterior sale sin `leave`, su lugar se guarda 30 s y luego se libera.
  - impacto: alto
- A3: en la app no hay renegociación de un enlace ya negociado. Por eso, una `offer` de alguien con quien ya hay un enlace negociado significa que esa persona lo rehízo: se cierra el viejo y se responde con uno nuevo.
- A4: mientras dura la espera, la persona puede seguir en la sucesión. Si el plan de caída llega a ella, falla sus dos intentos y pasa a la siguiente. `handOver` no la elige porque exige socket.

## Criterios de aceptación

- AC1: CUANDO se cae el socket de un invitado ENTONCES el anfitrión no envía `peer_left` ni un `room_state` sin él durante 30 s (`seatHold`), y la persona sigue en la lista y en su puesto de la sucesión.
- AC2: CUANDO el invitado vuelve dentro de la espera con un `join` con su `peerId`, el código correcto y el mismo nombre ENTONCES recibe un `welcome` con su mismo id, conserva su puesto y su hora de llegada en la sucesión, y los demás no reciben `peer_joined`. Esto también vale si el anfitrión aún no había notado la caída: su socket viejo se cierra.
- AC3: CUANDO pasa la espera sin que vuelva ENTONCES el anfitrión envía `peer_left` y la sucesión sin él. Si vuelve después, entra con un id nuevo, al final.
- AC4: CUANDO un `join` trae el `peerId` de un lugar guardado con otro nombre ENTONCES recibe un id nuevo y el lugar sigue guardado.
- AC5: CUANDO un invitado sale de la frecu ENTONCES envía `leave` antes de cerrar el socket, y el anfitrión envía `peer_left` y la sucesión sin él al instante.
- AC6: CUANDO un invitado se reconecta de forma normal ENTONCES su `join` lleva su id en `peerId`, y al recibir el `welcome` con su mismo id el repositorio lo sigue reconociendo con ese id.
- AC7: CUANDO llega el `welcome` con el mismo id ENTONCES la voz solo rehace los enlaces caídos (reconectando, desconectados o inexistentes con alguien de la lista): ofrece de nuevo solo a esas personas y conserva los demás enlaces. Quien recibe esa `offer` sobre un enlace ya negociado cierra el viejo y responde con uno nuevo.

## Diseño

- `SignalingServerDataSource` recibe `seatHold` en el constructor. Por defecto vale `NetworkConstants.seatHold` (30 s) y `Duration.zero` en pruebas, igual que `watchdogInterval`. Con cero se comporta como hoy, y las pruebas existentes no cambian.
- Cuando cae el socket de un invitado (`onDone`/`onError`) o vence su pulso, el anfitrión guarda su lugar en lugar de llamar a `_handlePeerLeft`. Quita su canal y su `_peerLastSeen`, conserva su `Participant` y su miembro en `SuccessionLedger`, y arma un `Timer` en `_held[peerId]`. Si el `Timer` vence, la salida es la de siempre. `stop` cancela los `Timer`.
- En `_processJoin`, el lugar guardado es `_held` (o un participante con socket vivo) con el mismo id y el mismo nombre. Entra con `returning`, sin `peer_joined` ni `host_changed`. `succession.add` reasigna la clave, así que el mapa conserva el orden y `joinedAt`.
- `leave` va en la unión `SignalingMessage` con `@FreezedUnionValue('leave')`. El enrutado lo atiende con `_handlePeerLeft` inmediato, y los demás `switch` exhaustivos lo nombran sin efecto. El cliente lo envía en `_teardownConnection` si está unido como invitado.
- `_attemptRejoin` envía `peerId: target.peerId ?? _localParticipantId`.
- `VoiceRepositoryImpl._handleWelcome`, con el mismo id, cierra y vuelve a ofrecer a quien está en la lista con un enlace `reconnecting`, `disconnected` o sin enlace. `PeerConnectionDataSource._handleOffer`, si el enlace ya tenía descripción remota, lo cierra y crea uno nuevo.

## Archivos

- modificar lib/core/constants/network_constants.dart — `seatHold` de 30 s.
- modificar lib/features/room/data/models/signaling_message.dart — mensaje `leave`.
- modificar lib/features/room/data/models/signaling_message.freezed.dart — generado por build_runner.
- modificar lib/features/room/data/models/signaling_message.g.dart — generado por build_runner.
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — guardar el lugar, devolverlo y liberar al vencer.
- modificar lib/features/room/data/datasources/signaling_server_routing.dart — atender `leave`.
- modificar lib/features/room/data/datasources/host_probe.dart — nombrar `leave` en el `switch`.
- modificar lib/features/room/data/datasources/peer_connection_signaling.dart — nombrar `leave` en el `switch`.
- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — una `offer` sobre un enlace negociado lo rehace.
- modificar lib/features/room/data/repositories/room_repository_messages.dart — enviar `leave` al salir y nombrarlo en el `switch`.
- modificar lib/features/room/data/repositories/room_repository_reconnection.dart — reconectar con el id propio.
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — rehacer los enlaces caídos al volver con el mismo id y nombrar `leave`.
- crear test/features/room/data/seat_hold_test.dart — AC1 a AC6 con el servidor real.
- crear test/features/room/data/seat_return_voice_test.dart — AC7.
- modificar docs/protocolo.md — `leave`, lugar guardado y reconexión con el mismo id.
- modificar docs/audio.md — la voz al volver con el mismo id.

## Tareas

- [x] T1: El anfitrión guarda el lugar de quien se cae y atiende `leave`
  - files: lib/core/constants/network_constants.dart, lib/features/room/data/models/signaling_message.dart, lib/features/room/data/models/signaling_message.freezed.dart, lib/features/room/data/models/signaling_message.g.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, lib/features/room/data/datasources/signaling_server_routing.dart, lib/features/room/data/datasources/host_probe.dart, lib/features/room/data/datasources/peer_connection_signaling.dart, lib/features/room/data/repositories/room_repository_messages.dart, lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/seat_hold_test.dart
  - ac: AC1, AC2, AC3, AC4, AC5
  - verify: flutter test test/features/room/data/seat_hold_test.dart
- [x] T2: El invitado vuelve con su id y sale con `leave`
  - files: lib/features/room/data/repositories/room_repository_reconnection.dart, lib/features/room/data/repositories/room_repository_messages.dart, test/features/room/data/seat_hold_test.dart
  - ac: AC5, AC6
  - verify: flutter test test/features/room/data/seat_hold_test.dart
- [x] T3: La voz rehace solo los enlaces caídos al volver con el mismo id
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/seat_return_voice_test.dart
  - ac: AC7
  - verify: flutter test test/features/room/data/seat_return_voice_test.dart
- [x] T4: Documentar el lugar guardado y `leave`
  - files: docs/protocolo.md, docs/audio.md
  - ac: AC1, AC5, AC7
  - verify: flutter test test/features/room/data

## Riesgos

- R1: con `seatHold` en cero en pruebas, las pruebas existentes no ven la espera. Las nuevas fijan `seatHold` a mano.
- R2: una frecu abierta en un simulador iOS ocupa el puerto 47800 y tumba `room_repository_test.dart`: hay que cerrarla antes de verificar.
- R3: rehacer un enlace que el otro lado aún cree vivo deja de tolerar la renegociación. Hoy no se usa (A3).

## Cierre

### Resumen

- Antes, quien perdía el socket salía al instante. Ahora el anfitrión le guarda el lugar 30 s (`NetworkConstants.seatHold`): sigue en la lista y en su puesto de la sucesión, sin `peer_left`. Si vuelve con un `join` con su `peerId`, el código y el mismo nombre, recupera su id, su puesto y su hora de llegada, sin `peer_joined`. Si el anfitrión aún no había notado la caída, se cierra el socket viejo. Si no vuelve en 30 s, sale como antes.
- Al reconectar, el invitado manda su id en `join.peerId`.
- Mensaje nuevo `leave` (cliente → anfitrión, aditivo): al salir a propósito, el invitado lo envía antes de cerrar el socket y el anfitrión lo saca al instante.
- Voz: al volver con el mismo id tras una caída, solo rehace los enlaces caídos o inexistentes y conserva los vivos. Una `offer` sobre un enlace ya negociado cierra el viejo antes de encolarse y se responde con uno nuevo.
- Verificado: `flutter analyze` sin avisos y `flutter test` completo en verde (1280 pruebas), con 13 nuevas en `seat_hold_test.dart` y `seat_return_voice_test.dart`, sin tocar ninguna existente.

### Desviaciones

- Se añadió al alcance `lib/features/room/presentation/providers/room_provider.g.dart` (T1). build_runner regeneró su hash y el check `generated` lo exige.
- Se añadió al alcance `lib/features/room/data/datasources/peer_connection_signaling.dart` (T3). La `offer` que rehace un enlace cierra el viejo al llegar, antes de encolar sus candidatos ICE: si se cerrara dentro de la cola, esos candidatos se descartarían.
- La voz solo rehace enlaces si antes se perdió el socket (`_dropped`). Así, un `welcome` que llega mientras se entra a la malla no duplica las ofertas: lo cubre la prueba F1 de `voice_mesh_test.dart`.
- `docs/dominio.md` recibe el término «Lugar guardado».

### Decisiones

- `seatHold` vale `Duration.zero` por defecto en pruebas, como `watchdogInterval`. Con cero, el servidor se comporta como antes, así que las pruebas existentes siguen igual.
- El lugar se guarda solo a invitados: el anfitrión, y quien ocupa un lugar heredado aún vacío, salen como antes.
- En `_routeFrom`, `ping` y `leave` van a `_control` para no superar la complejidad máxima.

### Pendientes

- Probar en teléfonos reales una caída de Wi-Fi corta: que la persona vuelva a su puesto y que la voz se rehaga con quien tenía el enlace caído.
