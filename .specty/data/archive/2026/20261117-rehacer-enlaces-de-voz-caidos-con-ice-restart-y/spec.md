---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C2
---

# Rehacer enlaces de voz caídos con ICE restart y negociación sin glare

## Objetivo

Que un enlace de voz caído entre dos personas que siguen en la frecu vuelva solo, sin que nadie salga, y que dos teléfonos que se ofrecen enlace a la vez no se bloqueen. Cubre AC2 y AC3 de la épica: hoy `failed` o el tiempo agotado solo marcan el enlace como caído, y dos `have-local-offer` a la vez dejan el enlace colgado porque el error se descarta.

## Fuera de alcance

- PTT y micrófono ante el fallo de transmisión (C3); `voice_repository_impl.dart` no se toca.
- El enlace del audio compartido (`share_audio`), que tiene su propia negociación.
- Rehacer el enlace cuando solo el lado que no reintenta lo ve caído y el otro lo sigue viendo conectado.
- Probar en teléfonos reales (C8).

## Supuestos

- A1: flutter_webrtc 1.6.3 expone `restartIce()` en Android e iOS (verificado en el plugin), pero aquí no se usa: cuando llega una offer sobre un enlace ya negociado, el otro lado lo cierra y responde con uno nuevo (así vuelve quien regresa con su mismo id), de modo que un ICE restart sobre la misma conexión se trataría igual. El reintento es una oferta nueva con un enlace nuevo, que ya entiende cualquier versión de la app.
  - impacto: alto
- A2: No hace falta rollback de `setLocalDescription` (no está verificado en el plugin): ante el glare, el lado cortés cierra su enlace y responde a la offer del otro con uno nuevo.
  - impacto: alto
- A3: Los ids de la frecu son distintos y comparables como texto, así que los dos lados eligen sin hablar el mismo «líder» del par: el de id menor.
- A4: Esperas de 1, 2, 4, 8 y 16 s (cinco intentos) bastan para una caída breve sin gastar relé de más (riesgo R2 de la épica).

## Criterios de aceptación

- AC1: CUANDO el enlace de voz con otra persona pasa a `failed`, o no conecta (ni vuelve de «reconectando») a tiempo, mientras las dos siguen en la frecu ENTONCES solo el lado de id menor lo rehace con una oferta nueva, tras una espera que crece en cada intento y hasta un tope de intentos; el otro lado no ofrece y responde con un enlace nuevo; al conectar se reinicia la cuenta, y si la persona sale no se reintenta.
- AC2: CUANDO dos teléfonos se ofrecen enlace a la vez ENTONCES el de id menor descarta la offer que llega y espera su respuesta, el de id mayor cierra su oferta y responde a la del otro, y el enlace queda negociado con una sola conexión por lado.

## Diseño

En `PeerConnectionDataSource`:
- **Líder del par:** `_leads(peerId)` = `_localPeerId.compareTo(peerId) < 0`.
- **Ofertas en curso:** un conjunto `_offering` con los pares a los que este teléfono ofreció y aún no responden (entra al encolar `connectToPeer`, sale al aplicar la `answer` o al cerrar el par).
- **Glare** (`peer_connection_signaling.dart`): al llegar una offer de `from` con una oferta propia en curso y sin descripción remota, si este teléfono lidera la descarta; si no, cierra su enlace y la atiende con uno nuevo. Una offer sobre un enlace negociado sigue cerrándolo y respondiendo con uno nuevo.
- **Espera del enlace:** el límite `linkWaitLimit` corre también mientras el enlace está «reconectando»; al agotarse pasa a caído.
- **Reintento:** al pasar a caído (ICE `failed`/`closed` o espera agotada), si este teléfono lidera y el par sigue en la malla, programa un reintento con la espera `relinkDelays[n]` (parámetro del constructor, por defecto 1, 2, 4, 8 y 16 s). Al dispararse, si sigue caído, cierra el enlace conservando la cuenta y vuelve a `connectToPeer`. Conectar reinicia la cuenta; `peer_left`, `closePeer` y salir de la frecu cancelan el reintento y la olvidan.

## Archivos

- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — líder del par, ofertas en curso, espera también al reconectar y reintento con espera creciente y tope
- modificar lib/features/room/data/datasources/peer_connection_signaling.dart — offer que choca con una oferta propia: descartarla o ceder según el líder
- crear test/features/room/data/link_recovery_test.dart — pruebas de AC1 y AC2 sobre el datasource con conexiones de mentira
- modificar docs/protocolo.md — reglas de glare y reintento de enlaces en la sección WebRTC

## Tareas

- [x] T1: Negociación sin glare: el líder descarta la offer que choca y el otro cede
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, lib/features/room/data/datasources/peer_connection_signaling.dart, test/features/room/data/link_recovery_test.dart
  - ac: AC2
  - verify: flutter test test/features/room/data/link_recovery_test.dart
- [x] T2: Rehacer el enlace caído desde el líder con espera creciente y tope
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/link_recovery_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/link_recovery_test.dart test/features/room/data/voice_mesh_test.dart test/features/room/data/seat_return_voice_test.dart
- [x] T3: Documentar glare y reintento en el protocolo y pasar toda la suite
  - files: docs/protocolo.md
  - ac: AC1, AC2
  - verify: flutter analyze && flutter test

## Riesgos

- R1: El reintento cierra un enlace que estaba por volver solo de «reconectando». Mitigación: solo tras `linkWaitLimit` (15 s) sin volver.
- R2: Candidatos ICE de la oferta descartada llegan al líder y se aplican tras la respuesta del enlace nuevo. Mitigación: fallan sin efecto y su error ya se registra sin escapar.
- R3: Una app anterior que no reintenta ni cede ante el glare. Mitigación: con ella el líder igual reintenta y ella responde a su offer como hoy.

## Cierre

### Resumen

El lado de id menor de cada par rehace el enlace de voz caído (ICE `failed`, o sin conectar ni volver de «reconectando» en 15 s) con una oferta nueva, tras 1, 2, 4, 8 y 16 s y hasta cinco intentos; conectar reinicia la cuenta y `peer_left` o salir la cancelan. Si dos teléfonos se ofrecen a la vez, el de id menor descarta la offer que choca y el otro cede y responde con un enlace nuevo. Pruebas en `link_recovery_test.dart`; `flutter analyze` y `flutter test` en verde.

### Desviaciones

- El estado de los enlaces y el reintento pasaron a `peer_connection_links.dart` (solicitud S1), porque `peer_connection_datasource.dart` superaba las 500 líneas.

### Decisiones

- Oferta nueva en lugar de `restartIce()` (que flutter_webrtc 1.6.3 sí expone en Android e iOS): el otro lado ya trata una offer sobre un enlace negociado como enlace nuevo, y así funciona con apps anteriores.
- Sin rollback: el lado cortés cierra su enlace y responde con uno nuevo.
- La espera de 15 s también corre en «reconectando», para que un enlace medio caído llegue a reintentarse.

### Pendientes

- Probar en teléfonos reales que la voz vuelve tras un corte de enlace y que no hay glare al reconectar dos a la vez (C8).
- Si solo el lado de id mayor ve el enlace caído y el líder lo sigue viendo conectado, no se reintenta.
