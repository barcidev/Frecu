---
kind: standard
---

# Pedir el permiso de notificaciones al abrir o entrar a una frecu si falta (P477)

## Objetivo

Hoy Frecu solo pide el permiso de notificaciones en la bienvenida. Si la persona lo negó allí, o si Android restauró la copia de seguridad al reinstalar (vuelve `onboarding.completed`, no los permisos), Frecu nunca lo vuelve a pedir y la tarjeta de la frecu (Hablar, Salida de audio, Cerrar la frecu) no aparece aunque el servicio corra. Con este cambio, al abrir una frecu como anfitrión o al entrar como invitado, si el permiso falta y el sistema aún puede pedirlo, se pide con el diálogo del sistema una vez por frecu, después del micrófono y sin retrasar la entrada; si se concede, la tarjeta aparece en ese momento.

## Fuera de alcance

- La bienvenida (`permissions_step.dart`, `onboarding_permissions_provider.dart`) y la pantalla de Ajustes: siguen igual.
- UI nueva: no hay aviso, hoja ni toast cuando se niega o está negado para siempre; la frecu sigue igual.
- iOS: no tiene tarjeta de la frecu (`docs/plataforma.md`), así que ahí no se pide (ver A1).
- Los otros permisos que se piden al abrir la frecu (micrófono, Bluetooth para anunciarla) y su orden.
- La hoja Invitar y su QR (`invite_sheet.dart` y sus pruebas): los cambia otra sesión (P446).
- Pruebas en teléfonos reales (las hace la sesión principal) y pruebas unitarias de Kotlin (no hay en el repo).

## Supuestos

- A1: El permiso de notificaciones solo sirve para la tarjeta de la frecu de Android: en iOS no hay notificación de la frecu ni otra notificación local (no hay `UNUserNotificationCenter` en el código), así que pedirlo allí al entrar sería un diálogo sin efecto.
- A2: En Android, `permission_handler` no deja dos peticiones a la vez (la segunda falla con «A request for permissions is already running») y el micrófono se pide al unirse la voz (`initializeAudio` dentro de `joinMesh`, por `permission_handler` y, si hace falta, por `getUserMedia`). Pedir notificaciones cuando `joinMesh` termina evita el choque.
  - impacto: alto
- A3: Con el permiso recién concedido, Android no muestra solo la notificación del servicio que se publicó sin él: hay que volver a publicarla. `render()` en `FrecuRoomService.kt` no publica si el contenido no cambió, así que hace falta una orden que la publique igual.
- A4: En Android, consultar el estado no distingue «negado para siempre» (devuelve negado); al pedirlo, Android contesta sin mostrar diálogo. En Android 12 o anterior no hay diálogo: la petición devuelve el estado de las notificaciones de la app.
- A5: `_joinVoice` corre una sola vez por frecu (al crear, al unirse por IP o QR y al unirse por internet); reconectar o tomar la frecu no lo vuelve a llamar.

## Criterios de aceptación

- AC1: CUANDO se abre una frecu como anfitrión (`createRoom`) con tarjeta de la frecu (Android), el permiso de notificaciones negado y el sistema aún puede pedirlo ENTONCES `createRoom` devuelve la frecu sin esperar al permiso, y el permiso se pide una sola vez, después de que la voz termina de unirse (`joinMesh`, que pide el micrófono), no antes.
- AC2: CUANDO se entra como invitado (`joinRoom` por IP o QR, o `joinInternetRoom`) en las mismas condiciones ENTONCES el permiso se pide una sola vez, después de que la voz se une, y la entrada no espera la respuesta.
- AC3: CUANDO la persona concede el permiso ENTONCES la app pide a lo nativo volver a publicar la tarjeta (`refresh` por `frecu/room_service`) si el servicio corre; CUANDO lo niega ENTONCES la frecu sigue activa y no se vuelve a publicar nada.
- AC4: CUANDO el permiso ya está concedido (también limitado o provisional), o está negado para siempre o restringido, ENTONCES no se pide; CUANDO se pide ENTONCES el resultado distingue concedido de negado (negado para siempre cuenta como negado), y un fallo al consultar o pedir no deja la frecu en mal estado.
- AC5: CUANDO no hay tarjeta de la frecu (iOS, sin servicio nativo) ENTONCES no se pide el permiso.
- AC6: CUANDO se sale de la frecu, o se entra a otra, antes de que la voz termine de unirse o mientras el diálogo está abierto ENTONCES no se pide el permiso (si aún no se pidió) ni se vuelve a publicar la tarjeta.
- AC7: CUANDO llega `refresh` al servicio nativo ENTONCES vuelve a publicar la tarjeta vigente aunque no haya cambiado (con el permiso ya concedido se ve en la cortina); sin servicio no hace nada.
  - test: manual

## Diseño

- Dominio (`room`): caso de uso `AskRoomNotifications` (Dart puro, `UseCase<RoomNotificationsAsk, NoParams>`) sobre el `PermissionRepository` del dominio de permisos: consulta el estado de `AppPermission.notification`; si está concedido (también `limited` o `provisional`) devuelve `alreadyGranted` sin pedir; si está `permanentlyDenied` o `restricted` devuelve `denied` sin pedir; si no, lo pide y devuelve `granted` o `denied`. Los fallos del repositorio se devuelven como fallo.
- `RoomNotifier` (`room_provider.dart`): en `_joinVoice`, cuando `_joinMesh` termina, llama a `_askNotifications(session)`, sin esperar. Este solo sigue si la sesión de voz sigue siendo la misma y `foregroundServiceDataSourceProvider` tiene servicio nativo (`isAvailable`, solo Android); lo pide con `AskRoomNotifications` y el `permissionRepositoryProvider` existente (como ya hace `location_provider.dart`); si queda `granted` y la sesión sigue, llama a `refreshCard()`. Cualquier error queda en el registro.
- `ForegroundServiceDataSource.refreshCard()`: con el servicio en primer plano manda `refresh` por `frecu/room_service`; si no corre, no hace nada (el próximo arranque ya publica la tarjeta con el permiso).
- `FrecuRoomService.kt`: `refresh` llama a `repost()` en la instancia viva, que olvida lo mostrado (`shown = null`) y llama a `render()`.

## Archivos

- crear lib/features/room/domain/usecases/ask_room_notifications.dart — caso de uso que pide el permiso de notificaciones de la tarjeta solo si falta y el sistema aún puede pedirlo
- crear test/features/room/domain/ask_room_notifications_test.dart — pruebas del caso de uso
- modificar lib/features/room/data/datasources/foreground_service_datasource.dart — `refreshCard()` manda `refresh` con el servicio en primer plano
- crear test/features/room/data/foreground_service_refresh_test.dart — pruebas de `refreshCard()`
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — método `refresh` que vuelve a publicar la tarjeta
- modificar lib/features/room/presentation/providers/room_provider.dart — pedir el permiso tras unirse la voz y volver a publicar la tarjeta si se concede
- modificar lib/features/room/presentation/providers/room_provider.g.dart — hash regenerado por `build_runner`
- crear test/features/room/presentation/room_notification_permission_test.dart — pruebas de `RoomNotifier` al abrir y entrar
- modificar docs/plataforma.md — cuándo se pide el permiso de notificaciones

## Tareas

- [x] T1: Caso de uso para pedir el permiso de notificaciones solo si falta
  - files: lib/features/room/domain/usecases/ask_room_notifications.dart, test/features/room/domain/ask_room_notifications_test.dart
  - ac: AC4
  - verify: flutter test test/features/room/domain/ask_room_notifications_test.dart
- [x] T2: Volver a publicar la tarjeta de la frecu
  - files: lib/features/room/data/datasources/foreground_service_datasource.dart, test/features/room/data/foreground_service_refresh_test.dart, android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt
  - ac: AC3, AC7
  - verify: flutter build apk --debug && flutter test test/features/room/data/foreground_service_refresh_test.dart test/features/room/data/foreground_service_datasource_test.dart
- [x] T3: Pedir notificaciones al abrir o entrar a una frecu
  - files: lib/features/room/presentation/providers/room_provider.dart, lib/features/room/presentation/providers/room_provider.g.dart, test/features/room/presentation/room_notification_permission_test.dart, docs/plataforma.md
  - ac: AC1, AC2, AC3, AC4, AC5, AC6
  - verify: flutter test test/features/room/presentation/room_notification_permission_test.dart test/features/room/presentation/voice_join_race_test.dart test/features/room/presentation/turn_renewal_test.dart

## Riesgos

- R1: Otra petición de permisos en curso al terminar `joinMesh` (p. ej. Bluetooth para anunciar la frecu) haría fallar la de notificaciones. Mitigación: el fallo se registra y la frecu sigue; en la siguiente frecu se vuelve a intentar. Con «Dispositivos cercanos» ya dado, la de Bluetooth contesta sin diálogo.
- R2: El diálogo deja la app `inactive` un momento; Android 14+ podría negar un arranque pendiente del servicio. Mitigación: el servicio ya se reintenta al volver al frente (`onResumed`) y ese arranque publica la tarjeta con el permiso nuevo.

## Cierre

### Resumen

- T1: caso de uso `AskRoomNotifications` (dominio de `room`, Dart puro) sobre el `PermissionRepository` existente: no pide si el permiso ya está concedido (también limitado o provisional) ni si está negado para siempre o restringido; si falta, lo pide y devuelve `granted` o `denied`; los fallos vuelven como fallo.
- T2: `ForegroundServiceDataSource.refreshCard()` manda `refresh` por `frecu/room_service` solo con el servicio en primer plano; `FrecuRoomService.kt` lo atiende con `repost()`, que olvida lo mostrado y vuelve a publicar la tarjeta.
- T3: `RoomNotifier` llama a `_askNotifications` cuando `_joinMesh` termina (tras el micrófono), una vez por frecu y solo si hay tarjeta (`isAvailable`, Android); si se concede y la sesión de voz sigue, llama a `refreshCard()`. Documentado en `docs/plataforma.md`.
- Verificado: `flutter analyze` sin avisos, `flutter build apk --debug` compila y pasan las 1161 pruebas de `room`, `lobby`, `location` y `permissions`, con las nuevas de AC1–AC6. AC7 (la tarjeta aparece en la cortina al conceder) se comprueba a mano en el teléfono.

### Desviaciones

- Ninguna respecto a la spec aprobada.

### Decisiones

- En iOS no se pide al entrar: no hay tarjeta de la frecu ni otra notificación local (A1). La condición es `ForegroundServiceDataSource.isAvailable`, que solo es cierta con el servicio nativo de Android.
- El permiso se pide al terminar `joinMesh` y no antes de crear o unirse: así no choca con el del micrófono (A2) y no retrasa la entrada.
- El caso de uso vive en `room` (y no en `permissions`) porque solo sirve a la tarjeta de la frecu; usa el repositorio y las entidades del dominio de permisos.
- Sin UI nueva al negarlo: la frecu sigue igual y en la siguiente frecu se vuelve a pedir mientras Android lo permita.

### Pendientes

- Probar en el Samsung (Android 13+): con el permiso negado o tras restaurar la copia, abrir y entrar a una frecu muestra el diálogo después del micrófono y, al concederlo, la tarjeta aparece en ese momento (AC7); al negarlo, la frecu sigue.
