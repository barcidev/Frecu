---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C1
---

# Sondeo de voz y calidad según el ciclo de vida (`voice_level_sampler.dart`, `link_quality_monitor.dart`, `voice_repository_impl.dart`, contrato en `domain/repositories/voice_repository.dart`, llamada desde el ciclo de vida de `room_provider.dart`; sus pruebas)

## Objetivo

Que una frecu abierta gaste menos batería y CPU: los niveles de voz (`getStats`) siguen leyéndose cada 100 ms en primer plano (lo que pide el detector de voz) y pasan a cada 500 ms con la app en segundo plano, y la calidad de enlace deja de medirse en segundo plano; al volver, ambos retoman su ritmo al instante. Lo que se ve y se oye no cambia.

## Fuera de alcance

- Repintados de la sala, `VoiceState`, `FrLoop` y `MaskFilter.blur` (C2).
- Notificación y vigía de zona Wi-Fi (C3), Worker (C4, C5), Crashlytics (C6).
- Cambiar el umbral, el margen, la ventana de ruido o la retención en primer plano del detector de voz de micrófono abierto: solo se alarga su retención en segundo plano.
- Pausar del todo el sondeo de niveles en segundo plano (A2 de la épica: el detector de voz y `speakingPeers` siguen haciendo falta con la pantalla apagada).

## Supuestos

- A1: «Como mucho cada 200 ms» se cumple con el intervalo actual de 100 ms en primer plano: subirlo a 200 ms deja las pausas de 200 ms entre palabras iguales a la retención de 400 ms del detector (parpadeo en micrófono abierto) y rompe sus pruebas, que AC1 exige verdes. El ahorro va al segundo plano (500 ms), donde pasa casi toda una frecu con la pantalla apagada.
  - impacto: alto
- A2: Segundo plano = `AppLifecycleState.paused` o `hidden` (lo mismo que `reconnectsInBackground`); `inactive` (centro de control, selector de apps) sigue contando como primer plano.
- A3: En segundo plano la retención del detector pasa a `backgroundVoiceHold` (1100 ms, dos lecturas de 500 ms y margen) para que la voz no se apague entre lecturas (`talk_state` y atenuación intermitentes); en primer plano vuelve a `openMicVoiceHold` (400 ms). La ventana de ruido de 30 lecturas cubre ~15 s en segundo plano, suficiente para un ruido constante.
- A4: Al pausar la calidad de enlace en segundo plano se conserva lo medido (no se olvida ni se emite vacío): al volver, la primera medida se compara con la última anterior y la interfaz no parpadea a «bueno».
- A5: El cambio de modo se aplica desde `RoomNotifier` (vive toda la app, `keepAlive`) con un `AppLifecycleListener`; si la voz se crea estando ya en segundo plano, se le aplica el modo al crearla.

## Criterios de aceptación

- AC1: CUANDO la app está en primer plano en una frecu ENTONCES los niveles de voz (`getStats`) se leen como mucho cada 200 ms y la calidad de enlace cada 2 s, y el indicador de quién habla y el detector de voz de micrófono abierto siguen funcionando (sus pruebas siguen verdes).
- AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.

## Diseño

- `VoiceLevelSampler`: constantes `voiceLevelInterval` (100 ms, sin cambio) y `backgroundVoiceLevelInterval` (500 ms); método `setInBackground(bool)` que, si cambia y hay temporizador, lo rehace con el intervalo nuevo y, al volver a primer plano, lee una vez al instante.
- `LinkQualityMonitor`: `setInBackground(bool)`; en segundo plano cancela el temporizador sin olvidar lo medido; al volver, si hay oyentes, mide al instante y rearma el temporizador. Con oyentes nuevos en segundo plano no arranca.
- `VoiceActivityDetector.hold` pasa a poder cambiarse; la constante `backgroundVoiceHold` (1100 ms) vive junto a `openMicVoiceHold`.
- `VoiceRepository.setInBackground(bool inBackground)` (síncrono, `void`), implementado en `VoiceRepositoryImpl` delegando en el muestreo, el monitor y la retención del detector.
- `RoomNotifier.build` crea un `AppLifecycleListener(onStateChange: …)` (se libera en `onDispose`; si no hay `WidgetsBinding` se registra y se sigue sin él) que llama a `setInBackground(reconnectsInBackground(state))` solo si `voiceRepositoryProvider` existe; `_voiceListening` aplica el modo del estado actual al crear la voz. Los errores se registran con `AppLogger.w` sin romper la frecu.

## Archivos

- modificar lib/features/room/data/repositories/voice_level_sampler.dart — intervalos de primer y segundo plano y `setInBackground`
- modificar lib/features/room/data/repositories/link_quality_monitor.dart — pausa en segundo plano y medida inmediata al volver
- modificar lib/features/room/data/repositories/voice_activity_detector.dart — retención que se puede alargar en segundo plano (`backgroundVoiceHold`)
- modificar lib/features/room/domain/repositories/voice_repository.dart — contrato `setInBackground`
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — implementa `setInBackground`
- modificar lib/features/room/presentation/providers/room_provider.dart — `AppLifecycleListener` que cambia el modo del sondeo
- crear test/features/room/data/voice_level_sampler_test.dart — ritmos de primer y segundo plano del muestreo
- modificar test/features/room/data/link_quality_test.dart — pausa y reanudación del monitor
- modificar test/features/room/data/voice_noise_test.dart — la retención alargada no apaga la voz entre lecturas de 500 ms
- crear test/features/room/data/voice_background_test.dart — el repositorio lee cada 500 ms y alarga la retención en segundo plano
- crear test/features/room/presentation/voice_polling_lifecycle_test.dart — el ciclo de vida cambia el modo del sondeo de la voz

## Tareas

- [x] T1: Muestreo de niveles y monitor de calidad según primer o segundo plano
  - files: lib/features/room/data/repositories/voice_level_sampler.dart, lib/features/room/data/repositories/link_quality_monitor.dart, lib/features/room/data/repositories/voice_activity_detector.dart, test/features/room/data/voice_level_sampler_test.dart, test/features/room/data/link_quality_test.dart, test/features/room/data/voice_noise_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data
- [x] T2: Contrato del repositorio de voz y llamada desde el ciclo de vida de la frecu
  - files: lib/features/room/domain/repositories/voice_repository.dart, lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/presentation/providers/room_provider.dart, test/features/room/data/voice_background_test.dart, test/features/room/presentation/voice_polling_lifecycle_test.dart
  - ac: AC2
  - verify: flutter test test/features/room

## Riesgos

- R1: Con la retención de 1100 ms en segundo plano, quien deja de hablar con la pantalla apagada se anuncia callado ~0,7 s más tarde — no se ve y solo alarga un poco la atenuación.
- R2: Un doble `Fake` de `VoiceRepository` lanzaría al llamar a `setInBackground` — la llamada va en `try`/`catch` con registro, y los `Mock` devuelven nulo en un `void`.

## Cierre

### Resumen

- `VoiceLevelSampler` lee los niveles cada 100 ms en primer plano y cada 500 ms en segundo plano (`setInBackground`), con una lectura inmediata al volver.
- `LinkQualityMonitor` deja de medir en segundo plano sin olvidar lo medido y, al volver, mide al instante y sigue cada 2 s.
- `VoiceActivityDetector.hold` se puede cambiar: en segundo plano pasa a `backgroundVoiceHold` (1100 ms) para que la voz no se apague entre lecturas de 500 ms.
- `VoiceRepository.setInBackground` aplica los tres cambios; `RoomNotifier` lo llama desde un `AppLifecycleListener` (`paused`/`hidden` = segundo plano) y al crear la voz.

### Desviaciones

- El intervalo de primer plano se quedó en 100 ms (el plan inicial era 200 ms): a 200 ms las pausas entre palabras igualaban la retención de 400 ms y fallaban 7 pruebas del detector y de niveles que AC1 exige verdes. Se registró con `specty adjust`; el ahorro va al segundo plano.
- Se añadió la retención alargada en segundo plano (no estaba en el plan inicial), necesaria para no emitir `talk_state` y atenuación intermitentes a 500 ms.

### Decisiones

- `setInBackground` es síncrono (`void`) para que los dobles `Mock` existentes no fallen; la llamada desde `RoomNotifier` va en `try`/`catch` por los `Fake`.
- `inactive` cuenta como primer plano; se reutiliza `reconnectsInBackground`.

### Pendientes

- Comprobar en teléfonos reales (C9 de la épica) que con la pantalla apagada en micrófono abierto la voz se detecta sin cortes y la batería baja frente a develop.
