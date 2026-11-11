---
kind: standard
epic: 20261111-invitado-web
slice: C2
---

# Participante web en la app: `client: "web"` en el `join`, `web` en el participante, fuera de la sucesión, «Navegador» en la malla, aviso al entrar y mensajes de contrato compartidos

## Objetivo

La app reconoce a quien entra desde el navegador: el anfitrión lo marca `web` a partir del `client: "web"` de su `join`, lo deja fuera de la sucesión (nunca recibe la frecu ni se le espera en una caída), y todos ven «Navegador» bajo su nombre y el aviso «<nombre> entró desde el navegador», como el prototipo aprobado `docs/diseno/prototipo/invitado-web.html` («Entró desde el navegador»). Los mensajes de contrato en `cloud/test/fixtures/protocolo/` fijan el formato para Dart y TypeScript.

## Fuera de alcance

- La página del invitado web y su código TypeScript (C1, C3 a C6); de `cloud/` solo se añaden los mensajes de contrato.
- Que el invitado web vuelva a su mismo id con un anfitrión nuevo tras un traspaso o una caída (C5).
- Mandar `client` desde la app: la app sigue enviando su `join` sin ese campo.
- Cambiar la versión del protocolo (`v=1`).

## Supuestos

- A1: `client` en el `join` y `web` en el participante son aditivos: una app anterior ignora los campos desconocidos (Freezed sin `disallowUnrecognizedKeys`) y ve al invitado web como un invitado por internet más.
- A2: El invitado web siempre llega por el relé de la nube, así que también lleva `remote: true`; «Navegador» reemplaza a «Por internet» como leyenda.
- A3: Fuera de la sucesión, un anfitrión nuevo no le guarda lugar al invitado web: tras un traspaso entra con un id nuevo, y C5 lo resuelve en el invitado.
  - impacto: alto
- A4: El aviso de entrada del invitado web es el toast del prototipo (`webToast`, con el globo) en lugar de «<nombre> se unió» en la isla.

## Criterios de aceptación

- AC1: CUANDO llega un `join` con `client: "web"` ENTONCES el anfitrión lo admite con las mismas reglas que a cualquiera (código, versión, tope de 6) y su participante lleva `web: true` en `welcome`, `peer_joined` y la lista de participantes; un `join` sin `client` entra igual que hoy, con `web: false`.
- AC2: CUANDO un participante web está en la frecu ENTONCES no aparece en los `members` de `room_state` (ni en «¿Quién lleva la frecu?», ni en el plan de caída, ni en «si no vuelve, X toma la frecu») y `handOver` hacia él se niega.
- AC3: CUANDO un participante web está en la frecu ENTONCES bajo su nombre en la malla se lee «Navegador» con el ícono de globo en lugar de «Por internet»; las leyendas de enlace, silencio y habla siguen mandando sobre ella.
- AC4: CUANDO entra un participante web ENTONCES la app muestra el aviso «<nombre> entró desde el navegador» con el ícono de globo, en lugar de «<nombre> se unió».
- AC5: CUANDO se leen los mensajes de contrato de `cloud/test/fixtures/protocolo/` (`join` web, `join` de la app, `welcome` y `peer_joined` con un participante web) ENTONCES Dart los decodifica con `client` y `web`, y al codificar un `join` web produce el mismo JSON que su archivo.

## Diseño

- `SignalingMessage.join` suma `client` (`String?`, `includeIfNull: false`) y `JoinClient.web = 'web'`. `Participant` suma `@Default(false) bool web`.
- `SignalingServerDataSource._processJoin` pone `web: join.client == JoinClient.web` y solo llama `succession.add` si no es web. `handOver(to)` devuelve `false` si `to` es web. La hoja «¿Quién lleva la frecu?», `HostSilence` y el plan de caída ya salen de `succession.members`, así que no cambian.
- `MeshNode.web` y `MeshCaption.browser` («Navegador»), después de la distancia y el anfitrión, en lugar de `internet`. `MeshLabel` suma `captionIcon` (un `FrIcon` de 12 antes del texto) para el globo.
- `RoomPage._onPeopleChanged`: si quien entra es web, `showFrToast` con `FrToast.drawn(icon: FrIcons.globe)` y el texto `t.room.mesh.browserJoined`, sin el evento de la isla.
- Contrato: `cloud/test/fixtures/protocolo/join_web.json`, `join_app.json`, `welcome_web.json` y `peer_joined_web.json`, leídos con `File('cloud/test/fixtures/protocolo/…')`.

## Archivos

- modificar lib/features/room/domain/entities/participant.dart — campo `web`.
- modificar lib/features/room/domain/entities/participant.freezed.dart — regenerado por build_runner.
- modificar lib/features/room/domain/entities/participant.g.dart — regenerado por build_runner.
- modificar lib/features/room/data/models/signaling_message.dart — `client` del `join` y `JoinClient`.
- modificar lib/features/room/data/models/signaling_message.freezed.dart — regenerado por build_runner.
- modificar lib/features/room/data/models/signaling_message.g.dart — regenerado por build_runner.
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — `web` en el participante, fuera de la sucesión y sin traspaso hacia él.
- crear cloud/test/fixtures/protocolo/join_web.json — `join` del invitado web.
- crear cloud/test/fixtures/protocolo/join_app.json — `join` de la app, sin `client`.
- crear cloud/test/fixtures/protocolo/welcome_web.json — `welcome` con un participante web.
- crear cloud/test/fixtures/protocolo/peer_joined_web.json — `peer_joined` de un participante web.
- crear test/features/room/data/web_participant_test.dart — servidor con conexiones falsas: `web`, sucesión y traspaso (AC1, AC2).
- crear test/features/room/data/protocol_contract_test.dart — mensajes de contrato (AC5).
- modificar docs/protocolo.md — `client` en la tabla de mensajes y participante web en el modo internet.
- modificar lib/features/room/presentation/widgets/room_mesh_scene.dart — `MeshNode.web` y `MeshCaption.browser`.
- modificar lib/features/room/presentation/widgets/room_mesh.dart — texto e ícono de «Navegador».
- modificar lib/features/room/presentation/widgets/room_mesh_labels.dart — `captionIcon` en `MeshLabel`.
- modificar lib/features/room/presentation/pages/room_page.dart — aviso de entrada desde el navegador.
- modificar lib/i18n/strings.i18n.json — «Navegador» y «$name entró desde el navegador».
- modificar lib/i18n/strings_en.i18n.json — textos en inglés.
- modificar lib/i18n/strings.g.dart — regenerado por slang.
- modificar lib/i18n/strings_es.g.dart — regenerado por slang.
- modificar lib/i18n/strings_en.g.dart — regenerado por slang.
- crear test/features/room/presentation/web_participant_ui_test.dart — leyenda «Navegador» y aviso de entrada (AC3, AC4).

## Tareas

- [x] T1: `client: "web"` en el `join`, `web` en el participante, fuera de la sucesión y mensajes de contrato
  - files: lib/features/room/domain/entities/participant.dart, lib/features/room/domain/entities/participant.freezed.dart, lib/features/room/domain/entities/participant.g.dart, lib/features/room/data/models/signaling_message.dart, lib/features/room/data/models/signaling_message.freezed.dart, lib/features/room/data/models/signaling_message.g.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, cloud/test/fixtures/protocolo/join_web.json, cloud/test/fixtures/protocolo/join_app.json, cloud/test/fixtures/protocolo/welcome_web.json, cloud/test/fixtures/protocolo/peer_joined_web.json, test/features/room/data/web_participant_test.dart, test/features/room/data/protocol_contract_test.dart, docs/protocolo.md
  - ac: AC1, AC2, AC5
  - verify: flutter test test/features/room/data/web_participant_test.dart test/features/room/data/protocol_contract_test.dart test/features/room/data/room_succession_test.dart test/features/room/data/signaling_message_test.dart
- [x] T2: «Navegador» en la malla y aviso «entró desde el navegador»
  - files: lib/features/room/presentation/widgets/room_mesh_scene.dart, lib/features/room/presentation/widgets/room_mesh.dart, lib/features/room/presentation/widgets/room_mesh_labels.dart, lib/features/room/presentation/pages/room_page.dart, lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart, test/features/room/presentation/web_participant_ui_test.dart
  - ac: AC3, AC4
  - verify: flutter test test/features/room/presentation/web_participant_ui_test.dart test/features/room/presentation/room_mesh_scene_test.dart test/features/room/presentation/internet_room_ui_test.dart

## Riesgos

- R1: Sin lugar en la sucesión, el contador de ids de un anfitrión nuevo (`InheritedRoom.lastPeerNumber`) puede repetir el id que tenía el invitado web — C5 lo tiene en cuenta al volver tras un traspaso.

## Cierre

### Resumen

El `join` admite `client` (aditivo) y el anfitrión marca `web: true` al invitado desde el navegador, que no entra en la sucesión ni puede recibir la frecu. La malla muestra «Navegador» con un globo bajo su nombre y la app avisa «<nombre> entró desde el navegador». Los mensajes de contrato de `cloud/test/fixtures/protocolo/` (`join` web y de la app, `welcome` y `peer_joined` con un participante web) los lee una prueba de Dart; `docs/protocolo.md` y `docs/dominio.md` lo documentan.

### Desviaciones

- `FrToast` (fuera del plan, S1) corta el texto en una línea con elipsis: «<nombre largo> entró desde el navegador» desbordaba la fila.
- `meshCaption` se partió en leyendas de alerta y de papel, y la igualdad de `MeshNode` pasó a un registro de campos, para no superar la complejidad máxima al sumar `web`.
- `share_audio_provider.g.dart` entró al alcance porque su hash generado llegó desactualizado de develop; al final quedó igual que en develop.

### Decisiones

- `web` sale solo de `join.client == "web"`; el invitado web también lleva `remote: true` y «Navegador» reemplaza a «Por internet».
- El aviso del invitado web es el toast del prototipo (con globo) en lugar del evento «se unió» de la isla.
- La hoja «¿Quién lleva la frecu?», `HostSilence` y el plan de caída no cambian: ya salen de `succession.members`. `handOver` hacia un participante web devuelve `false`.

### Pendientes

- C5: tras un traspaso o una caída, el anfitrión nuevo no le guarda lugar al invitado web y su contador de ids (`InheritedRoom.lastPeerNumber`) puede repetir el id que tenía.
- Las pruebas de vitest del invitado (C1/C3) deben leer los mismos mensajes de contrato.
- Ver «Navegador» y el aviso en teléfonos reales (AC12 de la épica).
