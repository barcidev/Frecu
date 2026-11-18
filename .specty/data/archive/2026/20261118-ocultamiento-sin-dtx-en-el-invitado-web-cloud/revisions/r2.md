---
kind: standard
epic: 20261118-voz-en-movimiento-bufer-de-jitter-que-no
slice: C2
---

# Ocultamiento sin DTX en el invitado web

## Objetivo

El registro de diagnóstico del invitado web mide el ocultamiento sin contar los silencios por DTX, como la app (P422): con PTT suelto `in.concealedPct` ya no da 100 %.

## Fuera de alcance

- La app (corte C1) y desplegar el Worker o la web.

## Supuestos

- A1: Los navegadores dan `silentConcealedSamples` en `inbound-rtp`; si falta se toma como 0 y la métrica queda como antes.

## Criterios de aceptación

- AC1: CUANDO el invitado web registra la entrada de un enlace ENTONCES `in.concealedPct` es `(concealed − silentConcealed) / (total − silentConcealed) × 100`, `in.concealedAllPct` el de antes (con silencios) e `in.silentConcealed` el contador de silenciosas; con todo el ocultamiento silencioso `in.concealedPct` es 0.
- AC2: CUANDO alguien lee el README de cloud ENTONCES encuentra `in.concealedPct` sin silencios, `in.concealedAllPct` e `in.silentConcealed`.
  - test: manual

## Archivos

- modificar cloud/guest/diag.ts — ocultamiento sin silencios
- modificar cloud/test/diag.test.ts — prueba
- modificar cloud/README.md — campos nuevos

## Tareas

- [x] T1: Ocultamiento sin silencios por DTX en el invitado web
  - files: cloud/guest/diag.ts, cloud/test/diag.test.ts, cloud/README.md
  - ac: AC1, AC2
  - verify: cd cloud && npm test && npm run typecheck

## Cierre

### Resumen

El invitado web registra `in.concealedPct` sin los silencios por DTX (`(concealed − silent) / (total − silent)`), `in.concealedAllPct` con ellos e `in.silentConcealed`, como la app.

### Desviaciones

- El cálculo vive en `concealment()` para no pasar de complejidad 10 en `inboundSummary`.

### Decisiones

- Con todo el ocultamiento silencioso `in.concealedPct` es 0; las silenciosas se acotan a las ocultadas.

### Pendientes

- Ninguno propio: el Worker no se despliega en este cambio (sale en el próximo despliegue de join.frecu.app).
