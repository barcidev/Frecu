---
kind: standard
epic: 20261112-opcion-forzar-turn-para-pruebas-de-consumo
slice: C1
---

# App, voz: bandera FRECU_FORCE_RELAY (IceConfig) y iceTransportPolicy: 'relay' en PeerConnectionDataSource, con aviso en el log si no hay TURN, pruebas y la opción descrita en docs/protocolo.md

## Objetivo

Una compilación con `--dart-define=FRECU_FORCE_RELAY=true` fuerza que la voz use solo candidatos de relevo (TURN), para medir el consumo de datos del relé en pruebas. Sin la bandera nada cambia.

## Fuera de alcance

- El audio compartido (C2) y el invitado web (C3).
- Cualquier ajuste de la interfaz o de los ajustes de la app.

## Supuestos

- A1: la bandera es de compilación (`bool.fromEnvironment`), igual que `FRECU_CLOUD_URL`.
- A2: sin la bandera la configuración de `RTCPeerConnection` no lleva la clave `iceTransportPolicy`.

## Criterios de aceptación

- AC1: CUANDO `forceRelay` está activa ENTONCES la configuración de cada `RTCPeerConnection` de voz lleva `iceTransportPolicy: 'relay'`; sin ella la clave no existe.
- AC2: CUANDO `forceRelay` está activa y `iceServers` no tiene servidores TURN ENTONCES se registra un aviso en el log al crear el enlace; al iniciarse el datasource queda una línea de log con el estado de la bandera.

## Diseño

- `IceConfig` (`lib/core/constants/ice_config.dart`) con `forceRelay` y `fromEnvironment`, patrón de `CloudConfig`.
- `PeerConnectionDataSource({bool? forceRelay})`: por defecto `IceConfig.forceRelay`; `_config` añade `iceTransportPolicy` solo si está activa; `hasTurn` revisa `urls` con `turn:`/`turns:`.

## Archivos

- crear lib/core/constants/ice_config.dart — bandera de compilación
- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — política de relevo, aviso y log
- crear test/features/room/data/force_relay_test.dart — pruebas de AC1 y AC2
- modificar docs/protocolo.md — opción solo para pruebas de consumo

## Tareas

- [x] T1: IceConfig y política relay en PeerConnectionDataSource con pruebas
  - files: lib/core/constants/ice_config.dart, lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/force_relay_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data/force_relay_test.dart
- [x] T2: Documentar la opción en docs/protocolo.md
  - files: docs/protocolo.md
  - ac: AC1
  - verify: flutter analyze

## Riesgos

- R1: sin TURN la voz no conecta con la bandera activa — aviso en el log y solo en compilaciones de prueba.

## Cierre

### Resumen

`IceConfig.forceRelay` (`FRECU_FORCE_RELAY`) hace que `PeerConnectionDataSource` ponga `iceTransportPolicy: 'relay'` en cada enlace de voz, avise en el log si no hay TURN y deje una línea al iniciarse. Documentado en docs/protocolo.md como opción solo para pruebas de consumo.

### Desviaciones

- `_peerConnectionFor` se dividió en `_listenTo` y `_addLocalMedia` para respetar los límites de líneas y complejidad.

### Decisiones

- El aviso se emite al crear cada enlace (cuando ya se conocen los `iceServers`), no al iniciar.

### Pendientes

- Probar el consumo con la bandera en teléfonos reales con TURN.
