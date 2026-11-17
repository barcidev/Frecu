---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C1
---

# Sondeo de voz y calidad según el ciclo de vida (`voice_level_sampler.dart`, `link_quality_monitor.dart`, `voice_repository_impl.dart`, contrato en `domain/repositories/voice_repository.dart`, llamada desde el ciclo de vida de `room_provider.dart`; sus pruebas)

## Objetivo

Que una frecu abierta gaste menos batería y CPU: los niveles de voz (`getStats`) se leen cada 200 ms en primer plano y cada 500 ms con la app en segundo plano, y la calidad de enlace deja de medirse en segundo plano; al volver, ambos retoman su ritmo al instante. Lo que se ve y se oye no cambia.

## Fuera de alcance

- Repintados de la sala, `VoiceState`, `FrLoop` y `MaskFilter.blur` (C2).
- Notificación y vigía de zona Wi-Fi (C3), Worker (C4, C5), Crashlytics (C6).
- Cambiar el umbral, la retención o el margen del detector de voz de micrófono abierto: solo su ventana de piso de ruido se expresa en lecturas al nuevo ritmo.
- Pausar del todo el sondeo de niveles en segundo plano (A2 de la épica: el detector de voz y `speakingPeers` siguen haciendo falta con la pantalla apagada).

## Supuestos

- A1: «Como mucho cada 200 ms» significa que no se lee más a menudo: el intervalo de primer plano pasa de 100 a 200 ms y el de segundo plano es 500 ms.
  - impacto: alto
- A2: Segundo plano = `AppLifecycleState.paused` o `hidden` (lo mismo que `reconnectsInBackground`); `inactive` (centro de control, selector de apps) sigue contando como primer plano.
- A3: La ventana del piso de ruido (`openMicNoiseWindow`) pasa de 30 a 15 lecturas para seguir siendo ~3 s a 200 ms; en segundo plano (500 ms) cubre ~7,5 s, suficiente para un ruido constante.
- A4: Al pausar la calidad de enlace en segundo plano se conserva lo medido (no se olvida ni se emite vacío): al volver, la primera medida se compara con la última anterior y la interfaz no parpadea a «bueno».
- A5: El cambio de modo se aplica desde `RoomNotifier` (vive toda la app, `keepAlive`) con un `AppLifecycleListener`; si la voz se crea estando ya en segundo plano, se le aplica el modo al crearla.

## Criterios de aceptación

- AC1: CUANDO la app está en primer plano en una frecu ENTONCES los niveles de voz (`getStats`) se leen como mucho cada 200 ms y la calidad de enlace cada 2 s, y el indicador de quién habla y el detector de voz de micrófono abierto siguen funcionando (sus pruebas siguen verdes).
- AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.

## Diseño

- `VoiceLevelSampler`: constantes `voiceLevelInterval` (200 ms) y `backgroundVoiceLevelInterval` (500 ms); método `setInBackground(bool)` que, si cambia y hay temporizador, lo rehace con el intervalo nuevo y, al volver a primer plano, lee una vez al instante.
- `LinkQualityMonitor`: `setInBackground(bool)`; en segundo plano cancela el temporizador sin olvidar lo medido; al volver, si hay oyentes, mide al instante y rearma el temporizador. Con oyentes nuevos en segundo plano no arranca.
- `VoiceRepository.setInBackground(bool inBackground)` (síncrono, `void`), implementado en `VoiceRepositoryImpl` delegando en ambos.
- `RoomNotifier.build` crea un `AppLifecycleListener(onStateChange: …)` (se libera en `onDispose`; si no hay `WidgetsBinding` se registra y se sigue sin él) que llama a `setInBackground(reconnectsInBackground(state))` solo si `voiceRepositoryProvider` existe; `_voiceListening` aplica el modo del estado actual al crear la voz. Los errores se registran con `AppLogger.w` sin romper la frecu.

## Archivos

- modificar lib/features/room/data/repositories/voice_level_sampler.dart — intervalos de primer y segundo plano y `setInBackground`
- modificar lib/features/room/data/repositories/link_quality_monitor.dart — pausa en segundo plano y medida inmediata al volver
- modificar lib/features/room/data/repositories/voice_activity_detector.dart — ventana del piso de ruido a 15 lecturas (~3 s a 200 ms)
- modificar lib/features/room/domain/repositories/voice_repository.dart — contrato `setInBackground`
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — implementa `setInBackground`
- modificar lib/features/room/presentation/providers/room_provider.dart — `AppLifecycleListener` que cambia el modo del sondeo
- crear test/features/room/data/voice_level_sampler_test.dart — ritmos de primer y segundo plano del muestreo
- modificar test/features/room/data/link_quality_test.dart — pausa y reanudación del monitor
- modificar test/features/room/data/voice_levels_test.dart — tiempos al nuevo intervalo de 200 ms
- modificar test/features/room/data/open_mic_voice_test.dart — tiempos al nuevo intervalo de 200 ms
- modificar test/features/room/data/voice_noise_test.dart — ventana de 15 lecturas (~3 s)
- crear test/features/room/presentation/voice_polling_lifecycle_test.dart — el ciclo de vida cambia el modo del sondeo de la voz

## Tareas

- [ ] T1: Muestreo de niveles y monitor de calidad según primer o segundo plano
  - files: lib/features/room/data/repositories/voice_level_sampler.dart, lib/features/room/data/repositories/link_quality_monitor.dart, lib/features/room/data/repositories/voice_activity_detector.dart, test/features/room/data/voice_level_sampler_test.dart, test/features/room/data/link_quality_test.dart, test/features/room/data/voice_levels_test.dart, test/features/room/data/open_mic_voice_test.dart, test/features/room/data/voice_noise_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data
- [ ] T2: Contrato del repositorio de voz y llamada desde el ciclo de vida de la frecu
  - files: lib/features/room/domain/repositories/voice_repository.dart, lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/presentation/providers/room_provider.dart, test/features/room/presentation/voice_polling_lifecycle_test.dart
  - ac: AC2
  - verify: flutter test test/features/room

## Riesgos

- R1: Algunas pruebas de voz cuentan con lecturas cada 100 ms — se ajustan sus tiempos al nuevo intervalo sin cambiar lo que comprueban.
- R2: Un doble `Fake` de `VoiceRepository` lanzaría al llamar a `setInBackground` — la llamada va en `try`/`catch` con registro, y los `Mock` devuelven nulo en un `void`.
