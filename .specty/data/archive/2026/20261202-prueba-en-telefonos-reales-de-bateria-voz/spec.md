---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C9
---

# Prueba en teléfonos reales de batería, voz, notificación y TURN (manual), depende de C1, C2, C3, C4, C5, C6, C10, C11 y C12

## Objetivo

Comprobar en el Samsung SM-S948B que la épica cumple AC19, con develop al día (9df1f05). Una frecu por internet con la pantalla apagada debe gastar menos que con el develop de antes de la épica (8c3f412). La voz, el indicador de quién habla, el micrófono abierto, la atenuación y la notificación deben seguir bien. Y el anfitrión, el invitado app y el invitado web deben obtener TURN del Worker. Las cifras, el método y lo que no se pudo probar quedan en `docs/rendimiento.md`.

## Fuera de alcance

- Un segundo teléfono real: solo hay uno conectado. El otro participante es el invitado web en el navegador del Mac y, para TURN, la app en un simulador iOS.
- Desplegar el Worker: la versión en producción (2e9b4cd7, del 2026-11-17) ya tiene C4 y C5.
- Corregir lo que falle: se anota en la memoria de Specty.
- iPhone físico y Crashlytics con un proyecto de Firebase real.

## Supuestos

- A1: Basta un teléfono real (SM-S948B) como anfitrión, junto con el invitado web y el simulador iOS como invitados.
  - impacto: alto
- A2: «develop actual» de AC19 es 8c3f412, el develop del 2026-11-17 de justo antes del primer commit de la épica. Se compila igual que develop: APK profile con `FRECU_CLOUD_URL=https://join.frecu.app`, sin relé forzado.
- A3: El consumo se mide con dos datos: el tiempo de CPU del proceso de Frecu (utime + stime de `/proc/<pid>/stat`) y la caída del contador de carga de la batería (µAh). Las mediciones son con el teléfono desenchufado, la pantalla apagada y la frecu en silencio con un invitado web.
  - impacto: alto
- A4: Con el relé forzado (`FRECU_FORCE_RELAY=true` en la app, `relay=1` en el enlace web), si la voz pasa es que cada participante obtuvo credenciales TURN del Worker.

## Criterios de aceptación

- AC1: CUANDO el Samsung tiene abierta 30 min una frecu por internet con la pantalla apagada y un invitado web, una vez con develop y otra con 8c3f412, ENTONCES el tiempo de CPU de Frecu y la caída de carga son menores con develop.
  - test: manual
- AC2: CUANDO el Samsung comparte audio de otra app 10 min con la pantalla apagada en esa frecu, con develop y con 8c3f412 ENTONCES el invitado web oye el audio y el consumo de las dos queda medido y comparado.
  - test: manual
- AC3: CUANDO el Samsung de anfitrión, la app en un simulador iOS y el invitado web entran con el relé forzado a una frecu por internet ENTONCES la voz pasa entre los tres y el registro del Samsung no tiene «TURN credentials refused».
  - test: manual
- AC4: CUANDO se habla en la frecu del Samsung con PTT y con micrófono abierto, con la pantalla encendida y apagada ENTONCES el invitado web oye la voz, el indicador de quién habla se enciende en la sala y en la web, la música de otra app baja solo mientras alguien habla, y la tarjeta de la notificación muestra la frecu con botones que funcionan.
  - test: manual
- AC5: CUANDO se abre `docs/rendimiento.md` ENTONCES tiene el método, la tabla de antes y después de la batería, el resultado de TURN y de la prueba a mano, y lo que no se pudo probar con un solo teléfono.

## Diseño

- Se instalan tres APK profile con `adb install -r`, que conserva los datos y los permisos:
  - develop;
  - develop con `FRECU_FORCE_RELAY=true`;
  - 8c3f412, sacado con `git archive` a una carpeta temporal.
- La batería se mide igual con cada APK:
  - se abre una frecu por internet;
  - entra el invitado web desde el navegador del Mac;
  - se apaga la pantalla con `input keyevent KEYCODE_SLEEP`;
  - se lee `/proc/<pid>/stat` y `dumpsys battery` al empezar y a los 30 min (10 min con el audio compartido);
  - no se reinician las estadísticas del sistema.
- La voz al Samsung la genera el invitado web; la del Samsung, PTT con `input` o micrófono abierto. Para la atenuación suena música de otra app del teléfono.

## Archivos

- modificar docs/rendimiento.md — sección de batería, voz, notificación y TURN de C9, con el método, las cifras y lo que quedó fuera.

## Tareas

- [x] T1: Medir 30 min con la pantalla apagada y 10 min con audio compartido, con develop y con 8c3f412
  - files: docs/rendimiento.md
  - ac: AC1, AC2
  - verify: grep -q 'Batería' docs/rendimiento.md
- [x] T2: Probar TURN con el relé forzado (Samsung, simulador iOS y web) y a mano la voz, el indicador, el micrófono abierto, la atenuación y la notificación
  - files: docs/rendimiento.md
  - ac: AC3, AC4
  - verify: grep -q 'TURN' docs/rendimiento.md
- [x] T3: Dejar en `docs/rendimiento.md` el método, la tabla, los resultados y lo que no se pudo probar
  - files: docs/rendimiento.md
  - ac: AC5
  - verify: grep -q '8c3f412' docs/rendimiento.md && grep -q 'relé forzado' docs/rendimiento.md

## Riesgos

- R1: Con un solo teléfono, el ruido de otras apps afecta la caída de carga. Mitigación: comparar sobre todo el tiempo de CPU de Frecu, que no depende de las demás apps, y medir las dos corridas seguidas.
- R2: El APK de 8c3f412 puede no leer bien los datos que dejó develop. Mitigación: si falla al abrir, anotarlo y reinstalar develop al terminar.
- R3: El simulador iOS no responde a toques inyectados. Mitigación: pedirle a la persona que entre a la frecu desde el simulador.

## Cierre

### Resumen

- AC1: en 30 min con la pantalla apagada e invitado web, develop 9df1f05 gasta 30,7 s de CPU de Frecu (1,0 s/min) y 45 mAh (1,46 mAh/min). 8c3f412 gasta 198,9 s (6,6 s/min) y 85 mAh (2,83 mAh/min): −85 % de CPU y −48 % de carga. La versión de antes enviaba audio sin parar aunque nadie hablara.
- AC2: con audio compartido de YouTube Music durante 10 min, la web lo oye a 96 kbps. La carga queda igual (4,49 frente a 4,41 mAh/min) y el CPU de develop sube (13,8 frente a 7,65 s/min).
- AC3: con relé forzado, el Samsung, el simulador iOS y la web conectan por `relay` en las dos puntas, la web obtiene `turn status=200` y la voz pasa entre los tres. El simulador no registra «TURN credentials refused».
- AC4: PTT y Abierto, con la pantalla encendida y apagada, llegan a la web con «JORGE · HABLANDO». La música de otra app baja a 0,2 solo mientras alguien habla. La tarjeta funciona desde la pantalla de bloqueo: silenciar, salida de audio y cerrar la frecu.
- AC5: todo queda en docs/rendimiento.md, sección «Batería, voz, notificación y TURN».

### Desviaciones

- Dos corridas de 30 min se repitieron porque la pantalla se encendió.
- Tres fotos finales llegaron tarde por caídas de ADB, así que todo se compara por minuto.
- En la corrida de antes con audio compartido, la canción terminó unos 55 s antes de la foto final.
- La Grabadora de Voz de Samsung no deja captar su audio: se usó YouTube Music.
- La versión profile del Samsung no escribe en logcat. «Sin TURN credentials refused» se comprobó en el registro del simulador. Para el Samsung vale el supuesto A4: con el relé forzado su enlace quedó en `relay`.
- El PTT con la pantalla apagada se probó con el botón de audífonos (`KEYCODE_HEADSETHOOK` por `adb`). La voz del Samsung y del simulador fue una voz sintetizada del Mac, porque el navegador no tiene micrófono.

### Decisiones

- Con audio compartido la meta «baja la batería» no se cumple, pero tampoco empeora. Se deja medido y anotado (P486) en lugar de investigarlo aquí, porque la spec deja fuera arreglar fallos.

### Pendientes

- P483: con la pantalla apagada y el relé forzado, el enlace del Samsung con la web cayó 10 s y se rehízo solo.
- P484: en iOS se pide `captureEvent` a `frecu/wind_filter` cada 2 s sin implementación.
- P485: en Abierto, la atenuación se soltó hasta 5 s después de la voz.
- P486: el CPU con audio compartido fue más alto en develop, con la misma carga.
- Siguen abiertos los pendientes que necesitan dos teléfonos o un iPhone real, o encender y apagar la zona Wi-Fi con la frecu abierta (P379, P380, P406, P408, P409, P410).
