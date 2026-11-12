---
kind: epic
---

# Opción forzar TURN para pruebas de consumo

## Objetivo

Poder medir el peor caso de consumo de datos: una opción de compilación de la app (`--dart-define=FRECU_FORCE_RELAY=true`) y una opción del invitado web (`relay=1` en el fragmento o la consulta) que obligan a que todos los enlaces WebRTC (voz y audio compartido) usen solo candidatos del relé TURN de Cloudflare, aunque los dispositivos compartan Wi-Fi. Solo para pruebas; sin la opción nada cambia.

## Fuera de alcance

- Desplegar el Worker o compilar apps.
- UI nueva o texto en widgets; el indicador es solo log (app) y una etiqueta discreta (web).
- Forzar relé en frecus de la red local (sin TURN no hay candidatos: se avisa en el log).

## Supuestos

- A1: Solo las frecus por internet reciben credenciales TURN (`TurnCredentialsDataSource`); en red local `iceServers` es vacío y forzar relé la dejaría sin voz.
  - impacto: alto
- A2: El audio compartido usa conexiones nativas (Kotlin/Swift) que reciben `iceServers` por canal; hay que pasarles la política también.
- A3: Un enlace compartido normal nunca lleva `relay`; el invitado web solo la activa si el parámetro está presente con valor `1`.

## Criterios de aceptación

- AC1: CUANDO la app se compila con `FRECU_FORCE_RELAY=true` ENTONCES la configuración de cada `RTCPeerConnection` de voz lleva `iceTransportPolicy: 'relay'`; sin la bandera no lleva esa clave.
- AC2: CUANDO la bandera está activa y no hay servidores TURN ENTONCES se registra un aviso claro en el log.
- AC3: CUANDO la bandera está activa ENTONCES los enlaces de audio compartido (Android e iOS) reciben `iceTransportPolicy: relay` y lo aplican a su configuración.
- AC4: CUANDO el invitado web se abre con `relay=1` en el fragmento o la consulta ENTONCES crea sus `RTCPeerConnection` (voz y audio compartido) con `iceTransportPolicy: 'relay'`, deja una línea en el log y muestra una etiqueta discreta; sin el parámetro, la configuración es la de hoy.
- AC5: CUANDO se documenta ENTONCES docs/protocolo.md y cloud/README.md describen ambas opciones como «solo para pruebas de consumo».

## Diseño

- Dart: `IceConfig` en `lib/core/constants/ice_config.dart` (`bool.fromEnvironment('FRECU_FORCE_RELAY')`, como `CloudConfig`). `PeerConnectionDataSource` recibe `forceRelay` (por defecto el de la compilación). `ShareAudioRepositoryImpl` pasa `forceRelay` a las fábricas nativas por el canal (`iceTransportPolicy`).
- Web: `relayRequested(hash, search)` y `withRelay(config, on)` en `cloud/guest/mesh.ts`; `call.ts` los usa al crear pares.

## Cortes

- C1: App, voz: bandera `FRECU_FORCE_RELAY` (`IceConfig`) y `iceTransportPolicy: 'relay'` en `PeerConnectionDataSource`, con aviso en el log si no hay TURN, pruebas y la opción descrita en docs/protocolo.md
  - ac: AC1, AC2
- C2: App, audio compartido: la política de relé llega a las conexiones nativas de Android (Kotlin) y de iOS (Swift) por el canal
  - ac: AC3
  - depends: C1
- C3: Invitado web: opción `relay=1` en `cloud/guest/mesh.ts` y `call.ts` (voz y audio compartido) con log, etiqueta y pruebas vitest, y la opción descrita en cloud/README.md
  - ac: AC4, AC5

## Riesgos

- R1: Solo las frecus por internet reciben credenciales TURN; en una frecu local con la bandera no hay candidatos y no hay voz. La prueba de consumo vale solo en modo internet.
- R2: El invitado web se sirve desde `join.frecu.app`: la opción solo existe en dispositivos reales cuando el usuario despliegue el Worker con el invitado nuevo.
