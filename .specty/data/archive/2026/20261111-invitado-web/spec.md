---
kind: epic
---

# Invitado web desde el navegador

## Objetivo

Quien recibe el enlace de una frecu por internet entra desde el navegador del teléfono o del computador, sin instalar Frecu, y habla y escucha con su grupo como un invitado más. La página es TypeScript sin framework de UI, la sirve el mismo Worker de `cloud/` y sigue el prototipo aprobado `docs/diseno/prototipo/invitado-web.html`.

## Fuera de alcance

- Ser anfitrión, crear frecus o recibir la frecu en un traspaso desde el navegador.
- Frecus locales: el navegador exige HTTPS para el micrófono y no abre sockets a una IP local.
- Escanear QR, NFC, Bluetooth, mDNS, enviar SOS, compartir la ubicación y compartir el audio del teléfono desde el navegador.
- Selector de salida (altavoz, auricular, Bluetooth), filtro de viento y ecualización de voz en el navegador.
- Seguir en la frecu con la pantalla apagada o en segundo plano, notificación y PWA instalable.
- Registro de usuarios, límite gratis y función Pro.
- Cambiar el dominio del Worker (por ejemplo, a uno de frecu.app) y desplegarlo: lo decide el usuario.

## Supuestos

- A1: Safari en iPhone y Chrome en Android permiten `getUserMedia`, `RTCPeerConnection` y Opus con el STUN y TURN de Cloudflare, y la voz entre el navegador y la app llega como entre dos apps.
  - impacto: alto
- A2: La app acepta, sin cambios en su malla, un participante que solo recibe audio (oferta `recvonly`): su respuesta queda `sendonly` hacia él.
  - impacto: alto
- A3: El Worker sirve la página y sus archivos estáticos (assets de wrangler) en el mismo origen que `/rooms/<id>/guest` y `/rooms/<id>/turn`, así que no hace falta CORS. El dominio sigue siendo el de `FRECU_CLOUD_URL`.
- A4: `client: "web"` en el `join` y `web` en el participante son aditivos (`v=1`): una app anterior los ignora y ve al invitado web como uno más.
- A5: Para el invitado web, la caída y el traspaso por internet se reducen a volver al mismo socket de invitado con su id. Nunca toma la frecu.
- A6: Quien llega envía las ofertas, como hoy en la app, y el invitado web sigue la misma regla.

## Criterios de aceptación

- AC1: CUANDO alguien abre `/j/<id>#c=…` en un navegador ENTONCES ve la invitación del prototipo: el nombre y la nota de la frecu si el enlace los trae, «Por internet», el campo «Tu nombre» (recordado en ese navegador, con la firma de señal), «Entrar a la frecu» (apagado sin nombre) y «¿Tienes Frecu? Abrir en la app», que abre `frecu://join?x=…&c=…` como hoy. Usa el diseño Portadora, claro u oscuro según el sistema, en español o inglés según el navegador, y no carga nada de terceros.
- AC2: CUANDO al enlace le falta el código, o el navegador no tiene `getUserMedia` o `RTCPeerConnection` ENTONCES ve el aviso del prototipo: «Al enlace le falta el código de la frecu.», o «Este navegador no deja usar el micrófono. Abre el enlace en Chrome o Safari.» con «Copiar enlace».
- AC3: CUANDO toca «Entrar a la frecu» ENTONCES se pide el micrófono, se conecta a `wss://…/rooms/<id>/guest`, envía `join` con nombre, código, versión y `client: "web"`, pide TURN y entra en la malla. Ve la sala (isla «En línea · N/6», nombre de la frecu, «Anfitrión · nombre», malla, nota y «Por internet»), oye a todos y todos lo oyen.
- AC4: CUANDO mantiene el botón de hablar (o la barra espaciadora en un teclado) en PTT ENTONCES transmite solo mientras lo mantiene (`track.enabled`), envía `talk_state`, y la isla y su nodo dicen «Al aire». Cuando otro habla, la isla y su nodo lo muestran. En «Abierto» transmite siempre y tocar el botón lo silencia.
- AC5: CUANDO niega el permiso del micrófono ENTONCES entra igual a escuchar (oferta `recvonly`): la isla dice «Solo escuchas · N/6», el botón dice «Sin micrófono» y tocarlo vuelve a pedir el permiso. Si lo concede, renegocia y ya puede hablar.
- AC6: CUANDO no puede entrar ENTONCES ve el aviso del prototipo: `rejected(invalidAccessCode)` → «El código del enlace no coincide…» con «Abrir en la app Frecu»; `rejected(roomFull)` → «La frecu está llena…» con «Intentar de nuevo»; socket con `404` → «Esta frecu no está al aire» con «Intentar de nuevo»; `rejected(versionMismatch)` → un aviso para recargar la página.
- AC7: CUANDO un invitado web entra a una frecu ENTONCES en la app el anfitrión y los demás ven «Navegador» bajo su nombre y el aviso «nombre entró desde el navegador». Nunca está en la sucesión, ni se sugiere para recibir la frecu, ni se espera por él en una caída.
- AC8: CUANDO está en la frecu ENTONCES la pantalla no se apaga (Wake Lock) y la primera vez ve «Deja esta pestaña abierta…». Si vuelve a la pestaña tras salir de ella y la señalización o la voz cayeron, se reconecta con su mismo id y ve «Estuviste fuera de la pestaña…» con «Con la app sigues con la pantalla apagada».
- AC9: CUANDO toca «Salir» y confirma ENTONCES envía `leave` y vuelve a la invitación. CUANDO llega `room_closed` ENTONCES ve «Fin de la transmisión» con duración, personas y nota, «Descargar Frecu» y «Cerrar».
- AC10: CUANDO el anfitrión pasa la frecu (`host_handover`) o se cae (`host_lost`) ENTONCES el invitado web vuelve al mismo socket con su id y el turno conocido siguiendo el plan de caída por internet, sigue en la frecu con el nuevo anfitrión, la cabecera lo nombra, y la voz con los demás no se corta mientras tanto. Si nadie la toma, ve «Esta frecu no está al aire».
- AC11: CUANDO está en la frecu ENTONCES puede enviar y recibir los mensajes rápidos (en la isla, como en la app), ve el SOS de otra persona como en la app, oye el audio compartido con su franja, volumen propio y silencio (`share_offer` respondido `recvonly`), y «Compartir enlace» abre la hoja para compartir del sistema o, sin ella, copia el enlace.
- AC12: CUANDO se prueba en teléfonos reales (Safari en iPhone y Chrome en Android, con datos móviles, contra la app en Android y en iPhone) ENTONCES se cumplen AC3 a AC11.
  - test: manual

## Diseño

- **Dónde vive.** `cloud/guest/`: el código del invitado en TypeScript sin dependencias de UI. Un script de build con esbuild (viene con wrangler) lo empaqueta en `cloud/public/`, que wrangler sirve como assets (`[assets]` en `wrangler.toml`, con `run_worker_first` para `/rooms/*`). `/j/<id>` deja de devolver el HTML de `join_page.ts` y devuelve la página del invitado. La CSP pasa a `script-src 'self'`, con `connect-src 'self'` (más `wss:` del mismo host) y sin `unsafe-inline`.
- **Módulos.**
  - `protocol.ts`: tipos de los mensajes (espejo de `SignalingMessage`) y su lectura y escritura.
  - `session.ts`: `join`, `welcome`, `room_state`, rechazos, reconexión con `peerId` y `term`, y el plan de caída por internet.
  - `mesh.ts`: un `RTCPeerConnection` por persona, ofertas, respuestas, ICE, `recvonly` sin micrófono, y los enlaces del audio compartido.
  - `talk.ts`: PTT y modo abierto con `track.enabled` y `talk_state`.
  - `ui/`: pantallas en plantillas de texto, como el prototipo.
  - `wake.ts`: Wake Lock y `visibilitychange`.
  - `i18n.ts`: textos en es y en, copiados de las claves de slang.
  - El estado vive en un objeto con suscriptores: no hace falta un framework.
- **Dibujo.** La malla, la firma de señal, el círculo de quintas y la línea plana se copian del motor del prototipo (`engine.js`, `components.js`, CSS) a `cloud/public/vendor/`, como ya hace la landing en `web/public/vendor/`. Las fuentes (Archivo, Martian Mono, Doto) se copian de `assets/fonts` con su licencia.
- **Audio.** `getUserMedia` con `echoCancellation`, `noiseSuppression` y `autoGainControl`. Cada voz remota va en su propio `<audio playsinline>`, y el toque en «Entrar» desbloquea la reproducción. Las preferencias de códec piden Opus como la app.
- **Protocolo (aditivo, `v=1`).** El `join` lleva `client: "web"`. El servidor del anfitrión pone `web: true` en el participante (como `remote`) y no lo agrega a la sucesión. La app muestra «Navegador» en la malla y el aviso al entrar.
- **Contrato.** Mensajes JSON de ejemplo en `cloud/test/fixtures/protocolo/`. Los leen las pruebas de vitest del invitado y una prueba de Dart (`File('cloud/test/fixtures/…')`), para que el protocolo no se desincronice entre Dart y TypeScript.
- **Pruebas.** Con vitest: la sesión, el protocolo y la malla, con un WebSocket y un `RTCPeerConnection` falsos. Las rutas del Worker, en `worker.test.ts`. En Dart: el participante web y la sucesión. Lo visual y lo real se prueban a mano (AC12).

## Cortes

- C1: Página del invitado servida por el Worker: build de TypeScript, assets, fuentes, CSP, invitación con nombre recordado, «Abrir en la app» y avisos de enlace sin código o navegador sin soporte
  - ac: AC1, AC2
- C2: Participante web en la app: `client: "web"` en el `join`, `web` en el participante, fuera de la sucesión, «Navegador» en la malla, aviso al entrar y mensajes de contrato compartidos
  - ac: AC7
- C3: Entrar, hablar y escuchar: sesión, TURN, malla WebRTC, sala, PTT con barra espaciadora, modo abierto, rechazos, fuera del aire, salir y fin de la transmisión
  - ac: AC3, AC4, AC6, AC9
  - depends: C1, C2
- C4: Sin micrófono (solo escuchar y pedirlo de nuevo), Wake Lock, aviso de la primera vez y vuelta a la pestaña con reconexión
  - ac: AC5, AC8
  - depends: C3
- C5: Caída y traspaso del anfitrión por internet en el invitado web
  - ac: AC10
  - depends: C3
- C6: Mensajes rápidos, SOS recibido, audio compartido con volumen propio y «Compartir enlace»
  - ac: AC11
  - depends: C3
- C7: Pruebas en teléfonos reales y ajustes que salgan de ellas
  - ac: AC12
  - depends: C4, C5, C6

## Riesgos

- R1: En iPhone, Safari corta el micrófono en segundo plano o con la pantalla apagada — se acepta: Wake Lock mientras está en la pestaña, el aviso al volver y la invitación a la app. No se intenta evitarlo.
- R2: El protocolo queda en Dart y en TypeScript y puede desincronizarse — los mensajes de contrato compartidos (C2) fallan en las dos suites si uno cambia.
- R3: Los navegadores dentro de otras apps (WhatsApp, Instagram) pueden no dar el micrófono o bloquear el audio — se detecta la falta de `getUserMedia` y se ofrece «Copiar enlace» para abrirlo en Chrome o Safari (AC2).
- R4: Safari no reproduce audio sin un gesto del usuario — el toque en «Entrar» crea y arranca los `<audio>`. Si alguno no suena, un toque en la sala lo reintenta.
- R5: Micrófono abierto con altavoz en el navegador produce eco — se piden `echoCancellation` y `noiseSuppression`, y se comprueba en AC12.

## Cierre

### Resumen

Se completaron e integraron en `develop` los 7 cortes de la épica (`C1`–`C7`): página del invitado web en TypeScript puro (`cloud/guest/`) servida por el Worker de `cloud/` con esbuild y CSP estricta, participante web en la app (`client: "web"`, `Participant.web`, exclusión de la sucesión y fixtures de contrato en `cloud/test/fixtures/protocolo/`), malla WebRTC con PTT/abierto y TURN, flujo sin micrófono (`recvonly`) con Wake Lock y reconexión al volver a la pestaña, tolerancia a caída y traspaso por internet, mensajes rápidos, SOS, audio compartido con volumen propio y «Compartir enlace», además de los ajustes finales de `C7` (`cloud/test/` con 236 pruebas pasando y `flutter analyze && flutter test` limpios).

### Desviaciones

- En `C7`, la prueba en iPhone real mostró que la barra de volumen del audio compartido en Safari no tenía efecto; se corrigió `SharedAudioOut` / `ShareStrip` en `cloud/guest/ui/strip.ts` y `cloud/guest/share.ts` (forzar `GainNode` en iOS/iPadOS aunque `el.volume` sea escribible en JS, fijar `muted = true` y `volume = 0` antes de asignar `srcObject`, reanudar `AudioContext` en `attach`/`setLevel`, silenciar con `level <= 0` y actualizar sin foco) junto con 6 pruebas en `cloud/test/strip.test.ts`.
- El dominio propio del Worker (`join.frecu.app`) y los enlaces cortos (`/<alias>#<código>`) quedaron integrados fuera del alcance original en cortes complementarios previos al cierre de `C7`.

### Decisiones

- Mantener `cloud/guest/` sin framework de UI ni dependencias de terceros, empaquetado con `esbuild` en `cloud/public/` y probado con `vitest` y `dart` sobre fixtures compartidos.
- Identificar al invitado web con `client: "web"` y `web: true` de forma aditiva (`v=1`), excluyéndolo siempre de `RoomSuccession` y `seatHold` de anfitrión.
- Forzar la ruta `GainNode` de Web Audio en dispositivos iOS/iPadOS sin confiar solo en `volumeWorks(el)`.
- Dejar el despliegue en producción del Worker (`join.frecu.app`) bajo decisión explícita del usuario.

### Pendientes

- Despliegue del Worker (`P289`, `P322`, `P323`) y pruebas en producción con datos móviles, enlace corto y traspaso voluntario (`P271`, `P300`, `P301`, `P303`, `P310`).
- Mejoras y seguridad ya registradas en `specty memory`: `P258` (detector de voz real en micrófono abierto), `P259` (`DOWNLOAD_URL` a tiendas), `P270` (omitir `hostSecret` en `room_state` enviado a invitados web), `P273` (dividir `cloud/guest/mesh.ts`) y `P281` (decidir visibilidad de la franja de audio compartido durante «Reconectando»).
