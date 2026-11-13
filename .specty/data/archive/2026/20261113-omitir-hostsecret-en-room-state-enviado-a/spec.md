---
kind: quick
---

# Omitir hostSecret en room_state enviado a invitados web

## Objetivo

Evitar que los invitados conectados desde el navegador web reciban `hostSecret` dentro de los mensajes `room_state` emitidos por el servidor de señalización del anfitrión, manteniendo intacto el resto del estado de la sala y conservando `hostSecret` para los participantes de la app (anfitrión e invitados nativos) para que el traspaso por internet siga funcionando sin exponer la credencial de anfitrión al cliente web (P270).

## Archivos

- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — enviar `room_state` con `hostSecret: null` a participantes con `web: true` y completo a participantes de la app
- modificar test/features/room/data/web_participant_test.dart — verificar con pruebas unitarias de `SignalingServerDataSource` que los invitados web reciben `room_state` sin `hostSecret` (conservando el resto del estado) mientras los participantes de app sí lo reciben

## Tareas

- [x] T1: Omitir hostSecret en room_state enviado a participantes web y añadir pruebas unitarias
  - files: lib/features/room/data/datasources/signaling_server_datasource.dart, test/features/room/data/web_participant_test.dart
  - verify: flutter test test/features/room/data/web_participant_test.dart test/features/room/data/signaling_server_test.dart test/features/room/data/room_succession_test.dart && flutter analyze

## Cierre

### Resumen

Omitir hostSecret en room_state enviado a invitados web, mover envío/difusión a signaling_server_routing.dart y probar en web_participant_test.dart
