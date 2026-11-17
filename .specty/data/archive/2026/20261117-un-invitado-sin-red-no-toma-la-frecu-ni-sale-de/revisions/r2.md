---
kind: standard
follows:
  - 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
---

# Un invitado sin red no toma la frecu ni sale de ella

## Objetivo

Un invitado de una frecu por internet que se queda sin Wi-Fi ni datos unos segundos ya no la toma ni sale con «Se perdió la señal del anfitrión»: sigue reconectando mientras no alcance el punto de encuentro y vuelve a la misma frecu al volver la red. Si la toma por internet falla por la red, cierra lo que abrió y vuelve a reconectar en lugar de cerrar la frecu.

## Fuera de alcance

- Cambios en el Worker (`cloud/`).
- La reconexión sin plan de caída (frecu sin traspaso o siguiendo un `host_handover`), que ya no se rinde fuera de la vista.
- Frecus locales: su traspaso y su comprobación de red quedan como hoy.
- Pruebas en teléfonos reales (quedan como pendiente).

## Supuestos

- A1: Sin Wi-Fi ni datos, resolver por DNS el host del Worker (`CloudConfig`) falla o se agota en ~2 s, aunque Android conserve una IPv6 de IMS; con red, resuelve.
  - impacto: alto
- A2: Un fallo de red al abrir el relé llega como `SocketException`, `HttpException`, `TlsException` o `TimeoutException` (a veces dentro de `WebSocketChannelException`); un rechazo del Worker llega como `WebSocketException` con código HTTP y sigue como hoy.

## Criterios de aceptación

- AC1: CUANDO un invitado de una frecu por internet con traspaso pierde el socket y no alcanza el Worker ENTONCES no abre su relé de anfitrión ni la frecu pasa a `closed`: sigue en `reconnecting` aunque se agote el plan de caída, y CUANDO vuelve la red con el anfitrión vivo ENTONCES vuelve a la misma frecu como invitado.
- AC2: CUANDO la toma por internet falla por un error de red al abrir el relé ENTONCES cierra el relé y el servidor que abrió, deja de ser anfitrión y vuelve a reconectar con el plan de caída (sin `closed`); si después alcanza la nube y el anfitrión sigue caído, toma la frecu.
- AC3: CUANDO hay red y el anfitrión de verdad se cae ENTONCES el traspaso por internet y el local funcionan como hoy (las pruebas existentes siguen en verde).

## Diseño

- `CloudReach` (`lib/core/network/cloud_reach.dart`): resuelve el host de `CloudConfig` con tiempo límite de 2 s; una IP literal cuenta como alcanzable. Se inyecta en `RoomRepositoryImpl` (`cloudReachable`) para pruebas.
- `FailoverTake` por internet exige `networkUp()` y `cloudReachable()`.
- `_reconnect`: si el plan de caída de una frecu por internet se agota y la nube no se alcanza, vuelve a empezar el plan en lugar de rendirse.
- `_takeOver`: ante un error de red (`CloudRelayDataSource.isUnreachable`) en una frecu por internet, cierra relé y servidor, restaura el destino de invitado y vuelve a reconectar.

## Archivos

- crear lib/core/network/cloud_reach.dart — comprobar por DNS que se alcanza el Worker.
- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — clasificar un error de red al abrir el relé.
- modificar lib/features/room/data/repositories/room_repository_impl.dart — inyectar la comprobación de la nube.
- modificar lib/features/room/data/repositories/room_repository_reconnection.dart — no tomar sin nube y no rendirse sin nube.
- modificar lib/features/room/data/repositories/room_repository_takeover.dart — volver a reconectar ante un fallo de red en la toma.
- crear test/features/room/data/internet_guest_offline_test.dart — pruebas de AC1, AC2 y AC3.
- crear test/core/network/cloud_reach_test.dart — pruebas de la comprobación de la nube.

## Tareas

- [x] T1: Comprobar que se alcanza el Worker y clasificar errores de red del relé
  - files: lib/core/network/cloud_reach.dart, lib/features/room/data/datasources/cloud_relay_datasource.dart, test/core/network/cloud_reach_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/core/network/cloud_reach_test.dart
- [x] T2: Sin nube no tomar ni rendirse, y volver a reconectar si la toma falla por la red
  - files: lib/features/room/data/repositories/room_repository_impl.dart, lib/features/room/data/repositories/room_repository_reconnection.dart, lib/features/room/data/repositories/room_repository_takeover.dart, test/features/room/data/internet_guest_offline_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data

## Riesgos

- R1: Con la red caída sin fin, el invitado reconecta sin fin — es lo pedido; sale al pulsar «Salir».

## Cierre

### Resumen

- `CloudReach` resuelve por DNS el host del Worker (2 s de límite) y `CloudRelayDataSource.isUnreachable` distingue un fallo de red de un rechazo de la nube.
- En una frecu por internet, el paso `FailoverTake` solo toma la frecu si la nube se alcanzó al empezar la pasada del plan y se alcanza al tomarla (`_CloudPass`); si faltó, el plan vuelve a empezar (primero con el anfitrión) en lugar de rendirse, y el invitado sigue en «reconectando».
- Si la toma por internet falla por la red, cierra relé y servidor, deja de ser anfitrión y vuelve a reconectar con el plan de caída.
- Pruebas: `test/core/network/cloud_reach_test.dart` y `test/features/room/data/internet_guest_offline_test.dart` (AC1–AC3); `flutter analyze` sin avisos y `flutter test` en verde (1593).

### Desviaciones

- Además de comprobar la nube al tomar, se exige que se alcanzara al empezar la pasada: si la red vuelve justo antes del paso de tomar, los reintentos al anfitrión fallaron por la red y no prueban que se cayó (el Worker acepta un turno mayor aunque el anfitrión siga vivo).
- `_reconnect` y el paso de tomar se separaron en `_reconnectPass` y `_failoverTake`, y el relé por defecto en `_defaultRelay`, por los límites de complejidad y de líneas.

### Decisiones

- Sin red, el invitado de una frecu por internet con traspaso no se rinde nunca; sale al pulsar «Salir».
- Las frecus locales y la reconexión sin plan de caída quedan como estaban.

### Pendientes

- Probar en teléfonos reales (Samsung, frecu por internet, invitado sin Wi-Fi ni datos ~10 s).
- Hay 7 archivos de develop sin `dart format` (p. ej. `ptt_core.dart`, `app_router.dart`), ajenos a este cambio.
