---
kind: standard
epic: 20261111-invitado-web
slice: C4
---

# Sin micrófono (solo escuchar y pedirlo de nuevo), Wake Lock, aviso de la primera vez y vuelta a la pestaña con reconexión

## Objetivo

Quien niega el micrófono entra igual a escuchar, con la sala «Sin micrófono» del prototipo, y puede volver a pedirlo con un toque para hablar. Mientras está en la frecu la pantalla no se apaga, la primera vez se le pide dejar la pestaña abierta y, si vuelve a la pestaña tras salir de ella y algo se cayó, se reconecta con su mismo id y se le cuenta lo que pasó (pantallas «Sin micrófono», «Primera vez» y «Volviste a la pestaña» de `docs/diseno/prototipo/invitado-web.js`).

## Fuera de alcance

- Seguir en la frecu con la pantalla apagada o en segundo plano: el navegador corta el micrófono y no se intenta evitarlo (R1 de la épica).
- Reconectar tras una caída con la pestaña a la vista, por `host_lost` o por `host_handover`: la caída y el traspaso del anfitrión son de C5.
- Cambios en la app, en el Worker o en el protocolo más allá de enviar el `peerId` ya documentado en el `join`.
- Detectar la voz en el navegador y el selector de salida.

## Supuestos

- A1: La app responde una `offer` `recvonly` con su transceptor de `addTrack`, que queda `sendonly` hacia el invitado (A2 de la épica), y una `offer` sobre un enlace ya negociado le hace cerrar el viejo y responder con uno nuevo (`_ifForMe` con `renew` en `peer_connection_signaling.dart`). Por eso sumar el micrófono es rehacer el enlace, no renegociar el mismo.
  - impacto: alto
- A2: El anfitrión guarda el lugar 30 s tras la caída del socket (`seatHold`): si el invitado vuelve antes, recibe su mismo id; si no, otro id al final, y rehace toda su malla.
- A3: Wake Lock de pantalla no necesita `Permissions-Policy` (por defecto `self`), lo dan Chrome en Android y Safari desde iOS 16.4, y el navegador lo suelta solo al ocultar la pestaña.
- A4: Al volver a la pestaña, los temporizadores congelados pueden disparar el latido de 15 s antes de que lleguen los mensajes guardados: esa falsa caída se trata igual que una real (vuelve con su mismo id y el anfitrión cierra el socket viejo).

## Criterios de aceptación

- AC1: CUANDO niega el permiso del micrófono ENTONCES entra a escuchar: ofrece con un transceptor `recvonly` (y al responder no suma uno propio), la isla dice «Solo escuchas · N/6» con el oído, el botón dice «Sin micrófono» con «Toca para permitir el micrófono y hablar», y PTT y «Abierto» quedan apagados.
- AC2: CUANDO toca «Sin micrófono» ENTONCES vuelve a pedir el permiso. Si lo concede, rehace cada enlace con el micrófono (cierra el viejo y vuelve a ofrecer; uno con su `offer` aún sin `answer` se rehace al llegarle) y ya puede hablar en PTT. Si lo vuelve a negar, sigue escuchando y la pista dice que lo permita en los ajustes del sitio.
- AC3: CUANDO está en la frecu ENTONCES pide Wake Lock de pantalla, lo vuelve a pedir al volver a la pestaña y lo suelta al salir o al terminar. Sin Wake Lock, o si el navegador lo niega, sigue igual.
- AC4: CUANDO entra a una frecu por primera vez en ese navegador ENTONCES ve «Deja esta pestaña abierta. La pantalla se queda encendida mientras estés en la frecu.», que se puede cerrar; las siguientes veces no lo ve.
- AC5: CUANDO la señalización cae (cierre o 15 s sin pulso) mientras está fuera de la pestaña o en los 15 s tras volver ENTONCES la sesión no termina: espera y, con la pestaña a la vista, abre de nuevo el socket de invitado y envía `join` con su `peerId`. Con el mismo id conserva los enlaces sanos, rehace los caídos y reenvía su `talk_state`; con otro id rehace toda la malla. Si el socket no abre (`404`) ve «Esta frecu no está al aire», y si lo rechazan, el aviso del rechazo.
- AC6: CUANDO la señalización cae con la pestaña a la vista, fuera de esos 15 s ENTONCES sigue como hasta ahora: «Esta frecu no está al aire».
- AC7: CUANDO vuelve a la pestaña y la señalización, algún enlace de voz o su micrófono cayeron ENTONCES se reconecta como en AC5, vuelve a pedir el micrófono si su pista terminó, y ve «Estuviste fuera de la pestaña. Mientras tanto no te oyeron ni oíste a tu grupo.» con «Con la app sigues con la pantalla apagada», que abre la página de Frecu. Si nada cayó, no ve el aviso.
- AC8: CUANDO se revisan en el navegador a tamaño de teléfono, en claro y en oscuro, «Sin micrófono», «Primera vez» y «Volviste a la pestaña» ENTONCES se ven como en el prototipo.
  - test: manual

## Diseño

- **Malla (`mesh.ts`).** El transceptor `recvonly` solo se suma al ofrecer: al responder, el de la `offer` remota ya recibe. `setStream(stream)` cambia el micrófono de los enlaces nuevos y `renew(peerId)` rehace un enlace en su cola (cierra y vuelve a ofrecer); si su `offer` aún espera la `answer`, lo marca y lo rehace al aplicarla. `redo(peerId)` lo rehace siempre (enlaces caídos).
- **Sesión (`session.ts`).** `holdDrop()` (opcional) dice si una caída tras el `welcome` debe esperar en vez de terminar. En espera, la fase sigue `joined` con `reconnecting: true`, sin socket ni latido, y avisa con `{ type: "suspended" }`. `resume()` abre otro socket y envía `join` con `peerId` (`joinMessage(nombre, código, peerId?)`). El `welcome` de vuelta conserva la hora de llegada y el máximo de personas y avisa con `{ type: "rejoined", sameId, others }`. Un rechazo, `host_lost`, un socket que no abre en 5 s o que se cierra antes del `welcome` terminan como en la primera unión. Los nombres siguen el diseño de C5 (`reconnecting`, `rejoined`, `join` con `peerId`), que hace lo mismo al caer el anfitrión, para que las dos ramas se fusionen sin chocar.
- **Pestaña (`wake.ts`, sin DOM).** `TabWatch` recibe la página (visibilidad, suscripción y `requestWakeLock` opcional): pide el bloqueo a la vista, lo vuelve a pedir al volver, avisa `onReturn` y expone `away` (oculta o vuelta hace menos de 15 s). `firstTabTip(storage)` dice una sola vez por navegador si toca el aviso.
- **Página.** `call.ts` une todo: `holdDrop` = `away`; al quedar en espera con la pestaña a la vista, o al volver, `resume()`; al volver, rehace los enlaces caídos, recupera el micrófono si su pista terminó y muestra el aviso si algo cayó. «Sin micrófono» llama a `askMic`: `requestMic()`, `Talk` nuevo con la pista, `setStream` y `renew` a cada enlace. `ui/notice.ts` pone el aviso (`.echo` del prototipo, con `UI.banner`) sobre los controles de la sala; `ui/room.ts` solo cambia la isla, el botón y la pista sin micrófono. El ícono `sun` del aviso se suma como `copy` y `download`.

## Archivos

- modificar cloud/guest/mesh.ts — `recvonly` solo al ofrecer, `setStream`, `renew` y `redo`.
- modificar cloud/guest/protocol.ts — `joinMessage` con `peerId` opcional.
- modificar cloud/guest/session.ts — espera tras una caída fuera de la pestaña y `resume()` con su `peerId`.
- crear cloud/guest/wake.ts — Wake Lock, vuelta a la pestaña y aviso de la primera vez, sin DOM.
- crear cloud/test/away.test.ts — malla sin micrófono y rehecha, espera y vuelta de la sesión, Wake Lock y aviso de la primera vez, con dobles.
- modificar cloud/guest/call.ts — pedir el micrófono de nuevo, Wake Lock, avisos y reconexión al volver.
- crear cloud/guest/ui/notice.ts — avisos «Primera vez» y «Volviste a la pestaña» sobre los controles de la sala.
- modificar cloud/guest/ui/room.ts — isla «Solo escuchas», botón «Sin micrófono» que pide el permiso y su pista.
- modificar cloud/guest/i18n.ts — textos es/en de los avisos y de sin micrófono.
- modificar cloud/guest/invitado.css — el aviso en la sala del navegador.

## Tareas

- [x] T1: Malla sin micrófono que se rehace al concederlo
  - files: cloud/guest/mesh.ts, cloud/test/away.test.ts
  - ac: AC1, AC2
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: Espera tras una caída fuera de la pestaña y vuelta con su peerId
  - files: cloud/guest/protocol.ts, cloud/guest/session.ts, cloud/test/away.test.ts
  - ac: AC5, AC6
  - verify: cd cloud && npm run typecheck && npm test
- [x] T3: Wake Lock, vuelta a la pestaña y aviso de la primera vez
  - files: cloud/guest/wake.ts, cloud/test/away.test.ts
  - ac: AC3, AC4
  - verify: cd cloud && npm run typecheck && npm test
- [x] T4: Sala sin micrófono, avisos y reconexión en la página
  - files: cloud/guest/call.ts, cloud/guest/ui/notice.ts, cloud/guest/ui/room.ts, cloud/guest/i18n.ts, cloud/guest/invitado.css
  - ac: AC1, AC2, AC4, AC7, AC8
  - verify: cd cloud && npm run typecheck && npm test

## Riesgos

- R1: C5 también vuelve al socket con `join.peerId` (caída y traspaso) y toca `session.ts` — mitigación: cambios acotados (`holdDrop`, `suspended`, `resume`) que C5 puede reutilizar; los conflictos al fusionar se resuelven conservando los dos.
- R2: Rehacer los enlaces al conceder el micrófono corta un instante la voz con cada persona — se acepta: la app no admite renegociar el mismo enlace (A1).
- R3: Sin anfitrión real no se prueba aquí la vuelta de punta a punta — mitigación: dobles en las pruebas y un anfitrión simulado con `wrangler dev`; los teléfonos reales quedan para C7.

## Cierre

### Resumen

- `mesh.ts`: el transceptor `recvonly` solo se suma al ofrecer; `setStream`, `renew` (rehace el enlace, o al llegar la `answer` si su `offer` está en curso) y `redo` (lo rehace siempre).
- `session.ts` y `protocol.ts`: con `holdDrop`, una caída tras el `welcome` queda en espera (`reconnecting`, aviso `suspended`); `resume()` abre otro socket con `join.peerId` y avisa `rejoined` con `sameId` y `others`, conservando la hora de llegada; los avisos de sockets viejos se ignoran; rechazo, `404` o 5 s sin abrir terminan como antes.
- `wake.ts` (sin DOM): `TabWatch` pide Wake Lock a la vista, lo vuelve a pedir al volver, lo suelta al ocultar o terminar, avisa `onReturn` y expone `away` (oculta o 15 s tras volver); `firstTabTip` una vez por navegador.
- Página: «Sin micrófono» vuelve a pedir el permiso (si lo niega, «El navegador bloqueó el micrófono…»; si lo concede, `Talk` nuevo y cada enlace rehecho), isla «Solo escuchas · N/6» con el oído, aviso «Deja esta pestaña abierta…» la primera vez y «Estuviste fuera de la pestaña…» con «Con la app sigues con la pantalla apagada» al volver si cayó la señalización, un enlace o el micrófono (`ui/notice.ts`).
- 27 pruebas nuevas en `cloud/test/away.test.ts`; `npm test` y `npm run typecheck` en verde.
- Revisado con `wrangler dev` y un anfitrión simulado a 375 × 812, en claro y oscuro: «Sin micrófono», pista de bloqueo, conceder el micrófono (PTT habilitado), aviso de la primera vez (no vuelve a salir), su cierre, y ocultar la pestaña, cerrar el socket y volver: `join` con `peerId: "peer_4"`, `talk_state` reenviado y el aviso de vuelta; sin errores de CSP.

### Desviaciones

- Al conceder el micrófono, los enlaces ya desconectados se rehacen al momento (`redo`) en vez de esperar una `answer` que no llegará.
- El aviso va a 46 px del borde (`.v-room.wr .echo`), sobre la cabecera como en el prototipo: la página no tiene la barra de estado del marco.

### Decisiones

- Sumar el micrófono es rehacer el enlace y no renegociarlo: la app cierra el enlace viejo ante una `offer` sobre uno negociado (`_ifForMe` con `renew`), y responde una `offer` `recvonly` con `sendonly` (A2 de la épica confirmado en `peer_connection_datasource.dart`).
- La espera solo aplica fuera de la pestaña o 15 s tras volver; con la pestaña a la vista la caída sigue siendo «fuera del aire», y `host_lost`/`host_handover` quedan para C5. Los nombres (`reconnecting`, `rejoined`, `join` con `peerId`) siguen el diseño de C5 para fusionar sin choques.
- Al volver con la sesión viva solo se rehacen los enlaces «reconectando» o «desconectados»; al volver a su lugar con el mismo id también los inexistentes, como dice el protocolo; con otro id se rehace toda la malla.

- Al incorporar develop (C5 ya fusionado), la espera se montó sobre la vuelta de C5: `resume()` es un intento de su `retry` (`resumed`, sin pasos), `join` con `{ peerId, term }`, `rejoined` con `gone` y `relink` para los enlaces; un rechazo al volver de la pestaña termina con su motivo y el aviso de vuelta solo sale si la vuelta la pidió la pestaña. Las pruebas de `away.test.ts` se adaptaron a esa firma.

### Pendientes

- P274: la vuelta a la pestaña (AC7) vive en `call.ts` con DOM y no tiene prueba automática.
- P272: comprobar con la app en teléfonos reales el enlace rehecho al conceder el micrófono y la vuelta con su mismo id (C7).
- P273: `mesh.ts` pasa de 300 líneas; `tuneOpus` y `fetchIceServers` podrían ir aparte.
