---
kind: standard
allowedDependencies:
  - path_provider
---

# Registro de diagnóstico en archivo para pruebas reales

## Objetivo

En compilaciones debug y profile la app escribe un registro de diagnóstico en un archivo de texto local (los mensajes de `AppLogger` y, mientras hay una frecu, una muestra compacta clave=valor y una línea por evento), para leerlo desde el Mac tras una prueba en moto y ver cómo sale y cómo llega el audio. En release no se activa y nada se sube a ningún lado.

## Fuera de alcance

- Subir o compartir el registro (ni Crashlytics ni red).
- Nivel de batería: `battery_plus` no está en el proyecto.
- Tipo de red celular (LTE/5G) e intensidad de señal: piden código nativo y permiso de teléfono; el tipo de red (wifi/celular) se deduce de los nombres de las interfaces con `dart:io`.
- Pantalla o botón para ver el registro.
- Cambios en `lib/bootstrap.dart`: el registro lo instala el gestor de la frecu al crearse (la portada lo crea al arrancar).

## Supuestos

- A1: `getApplicationSupportDirectory()` da `/data/user/0/com.frecu.frecu/files` en Android y `Library/Application Support` en iOS, legibles con `run-as` y `simctl get_app_container … data`.
  - impacto: alto
- A2: Los ids de par son identificadores aleatorios, no nombres; en el registro solo van sus 4 primeros caracteres. No se escribe el nombre del dispositivo Bluetooth.
- A3: Los mensajes de `AppLogger` pueden traer IPs o nombres: se limpian con `sanitizeCrashMessage` antes de escribirlos.
- A4: En `flutter test` existe la variable de entorno `FLUTTER_TEST`; con ella el registro no se instala ni muestrea (sin archivos ni temporizadores en las pruebas).

## Criterios de aceptación

- AC1: CUANDO la app corre en debug o profile ENTONCES `AppLogger` escribe cada mensaje, con hora local y milisegundos y sin datos personales, en `frecu-diagnostico.log` del directorio de soporte de la app; en release (o en pruebas) no se activa.
- AC2: CUANDO el archivo supera ~5 MB ENTONCES se renombra a `frecu-diagnostico.log.1` (reemplazando el anterior) y se sigue en uno nuevo.
- AC3: CUANDO se escribe una línea ENTONCES va a un búfer que se vacía con E/S asíncrona (cada 2 s y al pasar la app a segundo plano), sin bloquear la UI.
- AC4: CUANDO hay una frecu activa ENTONCES se escribe una línea `sample` clave=valor cada 2 s mientras transmite (PTT pulsado o micrófono abierto) y cada 10 s el resto, con estado, modo, rol, participantes, quién habla, ciclo de vida, tipo de red, relé, señalización y latido, nivel del micrófono propio en dBFS y piso de ruido estimado, ruta de audio; y por cada enlace su estado ICE/peer, tipo y protocolo de candidato local/remoto, RTT, bytes, y de salida bitrate, packetsSent, retransmisiones/nack, targetBitrate, qualityLimitationReason y lo que reporta el otro lado (fractionLost, RTT, jitter), y de entrada audioLevel, jitter, retardo medio del jitter buffer, perdidos, ocultación (concealed/total, concealmentEvents) y muestras insertadas/quitadas.
- AC5: CUANDO cambia RoomStatus, el ciclo de vida, la red, la ruta de audio, el PTT, el detector de voz (con su nivel), el audio compartido o empieza/termina la frecu ENTONCES se escribe una línea `event`; al empezar, una con la supresión de ruido/AGC/eco pedidos. Reconexiones, traspasos, rechazos de TURN y errores atrapados quedan por las líneas de `AppLogger`.
- AC6: CUANDO alguien lee la sección «Registro de diagnóstico» de docs/plataforma.md ENTONCES encuentra la ruta, los comandos para Android e iOS y qué se registra.
  - test: manual

## Diseño

- `lib/core/logging/diagnostic_log.dart`: formateo de línea y de campos clave=valor, `DiagnosticLogFile` (búfer, vaciado encadenado, rotación), `DiagnosticLog` global (instalar, escribir, vaciar) y `diagnosticLogEnabled(releaseMode:, testing:)`.
- `AppLogger` reenvía cada mensaje limpio a `DiagnosticLog` (no hace nada si no está instalado).
- Interfaces opcionales en dominio (`RoomDiagnostics`, `LinkDiagnostics`), como `RoomAliasSource`: las implementan `RoomRepositoryImpl` (relé, señalización, latido) y `VoiceRepositoryImpl` (nivel propio y enlaces, vía `PeerConnectionDataSource.readLinkDiagnostics`, que parsea `getStats`).
- `diagnostic_sampler_provider.dart`: lo crea `RoomNotifier.build` si el registro está activo; instala el archivo, vacía al pasar a segundo plano, escucha `roomProvider`, el estado, la voz y el audio compartido, y muestrea cada 2 s (escribe cada 2 s o cada 10 s).

## Archivos

- modificar pubspec.yaml — `path_provider` como dependencia directa
- modificar pubspec.lock — idem
- crear lib/core/logging/diagnostic_log.dart — sumidero de archivo
- modificar lib/core/logging/app_logger.dart — reenviar al sumidero
- crear lib/features/room/domain/repositories/room_diagnostics.dart — interfaces opcionales de diagnóstico
- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — diagnóstico de cada enlace de getStats
- modificar lib/features/room/data/datasources/signaling_client_datasource.dart — hora del último mensaje (latido)
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — implementar `LinkDiagnostics`
- modificar lib/features/room/data/repositories/room_repository_impl.dart — implementar `RoomDiagnostics`
- crear lib/features/room/presentation/providers/diagnostic_sampler_provider.dart — muestreador
- crear lib/features/room/presentation/providers/diagnostic_sampler_provider.g.dart — generado
- modificar lib/features/room/presentation/providers/room_provider.dart — crear el muestreador si el registro está activo
- crear test/core/logging/diagnostic_log_test.dart — formateo, rotación, release
- crear test/features/room/data/link_diagnostics_test.dart — lectura de getStats y tipo de red
- modificar docs/plataforma.md — sección «Registro de diagnóstico»

## Tareas

- [x] T1: Sumidero de archivo para AppLogger, solo fuera de release
  - files: pubspec.yaml, pubspec.lock, lib/core/logging/diagnostic_log.dart, lib/core/logging/app_logger.dart, test/core/logging/diagnostic_log_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/core/logging
- [x] T2: Diagnóstico de enlaces y de la sala en los repositorios
  - files: lib/features/room/domain/repositories/room_diagnostics.dart, lib/features/room/data/datasources/peer_connection_datasource.dart, lib/features/room/data/datasources/signaling_client_datasource.dart, lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/data/repositories/room_repository_impl.dart, test/features/room/data/link_diagnostics_test.dart
  - ac: AC4
  - verify: flutter test test/features/room/data/link_diagnostics_test.dart test/features/room/data/peer_connection_datasource_test.dart
- [x] T3: Muestreador de la frecu y documentación
  - files: lib/features/room/presentation/providers/diagnostic_sampler_provider.dart, lib/features/room/presentation/providers/diagnostic_sampler_provider.g.dart, lib/features/room/presentation/providers/room_provider.dart, docs/plataforma.md
  - ac: AC4, AC5, AC6
  - verify: flutter test test/features/room/presentation/room_flow_test.dart test/core/logging

## Riesgos

- R1: Escribir a disco en caliente — búfer y vaciado cada 2 s con E/S asíncrona; los fallos de E/S se ignoran.
- R2: Datos personales en mensajes existentes — se pasan por `sanitizeCrashMessage`.
- R3: `getStats` cada 2 s en la moto — ya lo hace el monitor de calidad; el muestreador no lanza otra lectura si la anterior sigue en curso.

## Cierre

### Resumen

Registro de diagnóstico en `frecu-diagnostico.log` (directorio de soporte de la app) solo en debug y profile: líneas de `AppLogger` limpias de datos personales, eventos de la frecu y muestras clave=valor (cada 2 s transmitiendo, 10 s el resto) con el estado de la sala, el micrófono propio (RMS en dBFS y piso de ruido) y, por enlace, candidatos, RTT, salida, lo que reporta el otro lado y entrada con jitter buffer y ocultación. Rota a 5 MB y vacía cada 2 s y al pasar a segundo plano.

### Desviaciones

- El diagnóstico de enlaces vive en un `part` nuevo, `peer_connection_diagnostics.dart`, para no pasar de 500 líneas en `peer_connection_datasource.dart` (S1).
- El muestreador es una clase que crea `RoomNotifier.build` con `listenSelf`, no un provider generado: escuchar `roomProvider` desde un provider creado por él sería una dependencia circular. No hay `diagnostic_sampler_provider.g.dart`.
- Prueba extra `test/features/room/presentation/diagnostic_sampler_test.dart`.

### Decisiones

- Activo con `!kReleaseMode` y sin `FLUTTER_TEST`, para que las pruebas no creen archivos ni temporizadores.
- Las interfaces de dominio usan getters (`linkDiagnostics`, `diagnosticFields`) para no apagar `one_member_abstracts`.
- El tipo de red sale de los nombres de las interfaces (`dart:io`), sin `connectivity_plus`.

### Pendientes

- Probarlo en teléfonos reales (Android y iPhone) y leer el archivo con los comandos de docs/plataforma.md.
- Sin batería ni tipo/intensidad de red celular: pedirían plugins o código nativo.
