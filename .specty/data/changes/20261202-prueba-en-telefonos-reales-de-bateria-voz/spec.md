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
