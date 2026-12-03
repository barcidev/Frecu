---
kind: standard
---

# Servicio de la frecu que se reintenta si Android no lo deja arrancar

## Objetivo

Si Android no deja arrancar el servicio en primer plano de la frecu (Android 14+ desde segundo plano, P427), la app lo sabe, lo vuelve a intentar al volver al frente y deja cada arranque, rechazo y reintento en `frecu-diagnostico.log`. Así la voz no se queda sin servicio (sin red ni micrófono en segundo plano) durante toda la frecu.

## Fuera de alcance

- Arrancar el servicio desde segundo plano por otra vía (alarmas exactas, notificaciones de alta prioridad): Android no lo permite con tipo micrófono.
- Avisar a la persona en pantalla de que el servicio no arrancó.
- iOS: no tiene servicio en primer plano.
- Cambiar la re-promoción de C7: una re-promoción fallida con el servicio ya en primer plano sigue sin detenerlo.

## Supuestos

- A1: el método nativo `start` puede devolver `false` (Android rechaza `startForegroundService`) o `true` y luego fallar `startForeground` en `promote()`; los dos casos son rechazos.
  - impacto: alto
- A2: un `start` que devuelve `null` (canal de prueba o versión sin respuesta) cuenta como arrancado, como hasta ahora.
- A3: el aviso nativo `stopped` llega a Dart después de la respuesta de `start`, porque los dos van por el hilo principal en orden.
- A4: el pendiente diferido «el servicio no arranca tras cambiar de frecu» es la misma causa: al cambiar de frecu desde un enlace la app suele estar `inactive` y el arranque se rechaza sin que Dart lo sepa; además, el `onDestroy` del servicio viejo no debe avisar de un rechazo del nuevo.
  - impacto: alto

## Criterios de aceptación

- AC1: CUANDO `start` devuelve `false` ENTONCES `isRunning` queda en falso y se registra `event fg_service state=refused reason=start`.
- AC2: CUANDO el servicio nativo no consigue pasar a primer plano en su primer arranque (o se destruye sin que la app lo pida) ENTONCES avisa a Dart con `stopped` por `frecu/room_service`, `isRunning` vuelve a falso y se registra `event fg_service state=refused reason=<motivo>`.
- AC3: CUANDO hay frecu activa, el servicio no está en primer plano y la app vuelve a `resumed` ENTONCES se reintenta una vez (`event fg_service state=retry reason=resumed`) con el contenido más reciente de la tarjeta; sin frecu activa o con el servicio activo no se hace nada.
- AC4: CUANDO el arranque funciona ENTONCES se registra `event fg_service state=started reason=<welcome|resumed>` y los cambios de la tarjeta que llegaron mientras no corría se ven en ese arranque.
- AC5: CUANDO se sale de la frecu mientras un arranque está en curso ENTONCES su respuesta no deja `isRunning` en verdadero y la frecu siguiente arranca de cero.
- AC6: CUANDO una re-promoción falla con el servicio ya en primer plano ENTONCES el servicio sigue y Dart no recibe `stopped` (comportamiento de C7).
  - test: manual
- AC7: CUANDO se compila con `flutter build apk --debug` ENTONCES el servicio nativo compila sin errores.
  - test: manual

## Diseño

- `ForegroundServiceDataSource` separa «hay frecu» (`_wanted`) de «el servicio está en primer plano» (`_isRunning`). `startService` y `updateNotification` y `show` guardan el estado si hay frecu; solo hablan con lo nativo si el servicio corre. Un arranque en curso (`_starting`) evita arranques dobles y un contador de sesión descarta respuestas de una frecu ya cerrada.
- `handleStopped(reason)` (método `stopped` del canal) pasa `_isRunning` a falso. `onResumed()` reintenta una vez si hay frecu y no corre.
- Eventos por un `logEvent` inyectable, por defecto `DiagnosticLog.event('fg_service', …)`.
- El proveedor `foregroundServiceDataSource` crea un `AppLifecycleListener(onResume: …)` (si hay `WidgetsBinding`) y lo suelta al desecharse.
- `FrecuRoomService.kt`: cada instancia guarda si la app pidió pararla (`stoppedByApp`) y el motivo de un rechazo; en `onDestroy`, si no lo pidió la app, avisa `stopped` con el motivo (`promote` o `destroyed`). `instance` solo se limpia si es esta instancia.

## Archivos

- modificar lib/features/room/data/datasources/foreground_service_datasource.dart — estado real del servicio, rechazo, aviso `stopped`, reintento y eventos.
- modificar test/features/room/data/foreground_service_datasource_test.dart — pruebas de rechazo, reintento, aviso nativo y salida durante el arranque.
- modificar lib/features/room/presentation/providers/room_provider.dart — reintento al volver al frente.
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — avisar a Dart cuando el servicio se detiene sin que la app lo pida.
- modificar docs/plataforma.md — describir el aviso, el reintento y los eventos.

## Tareas

- [x] T1: Estado real del servicio y reintento en el datasource
  - files: lib/features/room/data/datasources/foreground_service_datasource.dart, test/features/room/data/foreground_service_datasource_test.dart
  - ac: AC1, AC2, AC3, AC4, AC5
  - verify: flutter test test/features/room/data/foreground_service_datasource_test.dart
- [x] T2: Aviso nativo, reintento al volver al frente y documentación
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, lib/features/room/presentation/providers/room_provider.dart, docs/plataforma.md
  - ac: AC2, AC3, AC6, AC7
  - verify: flutter test test/features/room

## Riesgos

- R1: un reintento al volver al frente que Android también rechaza (p. ej. sin permiso de micrófono) — un solo intento por vuelta al frente y queda en el registro.

## Cierre

### Resumen

`ForegroundServiceDataSource` ya no da el servicio por activo antes de tiempo: separa «hay frecu» de «el servicio está en primer plano», trata un `start` en `false` (o con error) y el aviso nativo `stopped` como rechazo, reintenta una vez cada vez que la app vuelve al frente y escribe `event fg_service state=started|refused|retry reason=…` en `frecu-diagnostico.log`. `FrecuRoomService.kt` avisa `stopped` (`promote` o `destroyed`) cuando se detiene sin que la app lo pida. El proveedor reintenta con un `AppLifecycleListener`. Verificado: `flutter analyze` sin avisos, `flutter test` completo (1662 pruebas) y `flutter build apk --debug`.

### Desviaciones

- Lo que cambia mientras un `start` espera respuesta (contenido de la app, ubicación o estado de arranque) se manda en cuanto el servicio arranca (`_catchUp`).

### Decisiones

- Un `start` que responde `null` (canal de prueba) cuenta como arrancado, como antes; en iOS no hay eventos.
- El aviso `stopped` es por instancia (`stoppedByApp`): el `onDestroy` de un servicio viejo, parado por la app al cambiar de frecu, no marca como caído al nuevo.
- El pendiente «el servicio no arranca tras cambiar de frecu» se trata como la misma causa (arranque rechazado con la app `inactive`, sin reintento); queda cubierto por el reintento al volver al frente.

### Pendientes

- Probar en el Samsung (Android 16) unirse con la app inactiva y ver `fg_service state=refused` y luego `started reason=resumed` en el registro (AC6/AC7 manuales).
