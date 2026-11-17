---
kind: standard
follows:
  - 20261117-turn-solo-para-miembros-con-vida-corta-y-limite
---

# TURN reconoce al miembro por su red IPv6, no solo por la IP exacta

## Objetivo

`POST /rooms/<id>/turn` solo da credenciales si la IP de la petición coincide exactamente con la de un WebSocket abierto en la sala. Un teléfono con IPv6 puede pedir TURN con otra dirección de su misma red (direcciones temporales que rotan) y recibe `403`: en redes móviles con NAT simétrico se queda sin voz. Con este arreglo, en IPv6 basta con compartir el prefijo /64 con algún socket abierto de la sala; IPv4 sigue por IP exacta.

## Fuera de alcance

- El caso IPv4↔IPv6 (socket por una familia y petición por la otra): solo se mide en el registro del `403`.
- Renovar las credenciales al reconectar en frecus de más de 4 h (pendiente del cambio anterior).
- Desplegar el Worker y revisar la tasa de `403`.
- Cambios en la app Flutter o en el invitado web.

## Supuestos

- A1: `CF-Connecting-IP` trae una sola dirección IPv4 o IPv6 sin puerto ni zona; si no se puede interpretar, se compara como texto exacto (como hoy).
- A2: Las direcciones de un mismo teléfono comparten su /64 (SLAAC con direcciones temporales); compartir /64 entre personas distintas es raro y, en el peor caso, da TURN a alguien de la misma red que un miembro, que además debe conocer el id de 128 bits de la sala.
  - impacto: alto
- A3: El `k` del sobre `open` (hash de la IP exacta) no cambia: la app lo usa para bloquear códigos incorrectos por IP.

## Criterios de aceptación

- AC1: CUANDO un miembro conectado por IPv6 pide `/turn` con la misma dirección (aunque escrita en otra forma: comprimida con `::` o en mayúsculas) ENTONCES recibe `200`.
- AC2: CUANDO la petición llega desde otra dirección IPv6 del mismo /64 que un socket abierto de la sala ENTONCES recibe `200`; CUANDO llega desde otro /64 ENTONCES recibe `403`.
- AC3: CUANDO un miembro conectado por IPv4 pide `/turn` con la misma IP ENTONCES recibe `200`; CUANDO la pide otra IPv4 (aunque sea de la misma /24) ENTONCES recibe `403`.
- AC4: CUANDO una de las dos direcciones es IPv4 mapeada en IPv6 (`::ffff:a.b.c.d`) ENTONCES se trata como la IPv4 `a.b.c.d`.
- AC5: CUANDO se niega con `403` ENTONCES el `console.warn` dice la familia de la petición (IPv4/IPv6) y si la sala tiene sockets de la otra familia, sin registrar la IP; la sala no guarda IPs en claro, solo hashes.

## Diseño

- `cloud/src/ip.ts`: `ipNetwork(ip)` interpreta la dirección y devuelve su familia y la clave de red: IPv4 → `4:a.b.c.d`; IPv6 → `6:` + los 4 primeros grupos expandidos en minúsculas (el /64); IPv4 mapeada → como IPv4; ilegible → familia desconocida y la clave es el texto exacto.
- `Attachment` añade `n` (hash corto de la clave de red, como `ipKey`) y `f` (`4` | `6`) junto al `k` de siempre; `admit` los conserva.
- `turnAccess` compara el `n` de la petición con el de cada socket abierto; un socket sin `n` (anterior al despliegue) se compara por `k` exacto. Si no hay coincidencia devuelve la familia de la petición y si algún socket es de la otra familia, y `turnRoute` lo pone en el `console.warn`.

## Archivos

- crear cloud/src/ip.ts — interpretar la IP, familia y clave de red (/64 en IPv6)
- modificar cloud/src/room.ts — guardar `n`/`f` en el `Attachment` y reconocer al miembro por red
- modificar cloud/src/index.ts — registro del `403` con la familia y si hay sockets de la otra familia
- crear cloud/test/ip.test.ts — pruebas de la normalización y la clave de red
- modificar cloud/test/worker.test.ts — pruebas de `/turn` con IPv6, IPv4 y mapeada, y del registro
- modificar cloud/README.md — describir la regla de pertenencia por red
- modificar docs/protocolo.md — describir la regla de pertenencia por red

## Tareas

- [x] T1: Reconocer al miembro por su /64 en IPv6 y registrar la familia en el 403
  - files: cloud/src/ip.ts, cloud/src/room.ts, cloud/src/index.ts, cloud/test/ip.test.ts, cloud/test/worker.test.ts
  - ac: AC1, AC2, AC3, AC4, AC5
  - verify: cd cloud && npm test && npm run typecheck
- [x] T2: Documentar la regla en el README del Worker y en el protocolo
  - files: cloud/README.md, docs/protocolo.md
  - ac: AC2, AC5
  - verify: cd cloud && npm run typecheck

## Riesgos

- R1: Sockets abiertos antes del despliegue no tienen `n` — se comparan por `k` exacto, como hoy, hasta que reconecten.

## Cierre

### Resumen

`POST /rooms/<id>/turn` reconoce al miembro por su red: la IPv4 exacta o el prefijo /64 en IPv6 (normalizado; IPv4 mapeada cuenta como IPv4). El `Attachment` guarda solo hashes (`k` IP exacta, `n` red) y la familia `f`. El `403` registra la familia de la petición y si la sala tiene sockets de la otra, sin la IP. Verificado: `npm test` (299 pruebas) y `typecheck` de cloud, `flutter analyze` y `flutter test` (1635) en verde.

### Desviaciones

- Las pruebas de `/turn` por red van en `cloud/test/turn_network.test.ts` (añadido con `specty scope add`) en vez de `worker.test.ts`, que pasaba de 600 líneas.

### Decisiones

- `k` (hash de la IP exacta, el del sobre `open`) no cambia; la red va en un campo nuevo `n`, y un socket sin `n` (abierto antes del despliegue) se compara por `k`.
- `TurnAccess` pasa a ser una unión con `kind`, para llevar la familia y si hay sockets de la otra familia al registro del `403`.

### Pendientes

- Desplegar el Worker y medir en los registros los `403` IPv4↔IPv6 (el despliegue no forma parte de este cambio).
- Renovar las credenciales al reconectar en frecus de más de 4 h (viene del cambio anterior).
