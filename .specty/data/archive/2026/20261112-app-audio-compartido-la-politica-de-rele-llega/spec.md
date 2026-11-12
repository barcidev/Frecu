---
kind: standard
epic: 20261112-opcion-forzar-turn-para-pruebas-de-consumo
slice: C2
---

# App, audio compartido: la política de relé llega a las conexiones nativas de Android (Kotlin) y de iOS (Swift) por el canal

## Objetivo

Con `FRECU_FORCE_RELAY` activa, los enlaces del audio compartido (Android envía y recibe; iOS recibe en un corte aparte) usan solo candidatos de relevo, igual que la voz. Sirve para medir el consumo de datos por TURN. Sin la bandera nada cambia.

## Fuera de alcance

- El invitado web y la voz (ya cerrados).
- El Swift de iOS (ShareAudioReceiver.swift): corte nuevo de la épica.
- Probar el código nativo en teléfonos reales (queda anotado en memoria).

## Supuestos

- A1: el canal acepta un parámetro opcional `iceTransportPolicy` ('relay'); si falta, el nativo deja la política por defecto.
  - impacto: alto

## Criterios de aceptación

- AC3: CUANDO `FRECU_FORCE_RELAY` está activa ENTONCES `createOffer` y `createAnswer` del audio compartido envían `iceTransportPolicy: relay` por el canal y Kotlin (`IceTransportsType.RELAY`) lo aplica (el Swift de iOS pasa a un corte nuevo de la épica, por el límite de módulos; el canal ya lleva el parámetro y iOS lo ignora) a su configuración.
- AC4: CUANDO la bandera no está activa ENTONCES el canal no lleva `iceTransportPolicy` y nada cambia.

## Archivos

- modificar lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart — parámetro opcional en createOffer.
- modificar lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart — parámetro opcional en createAnswer.
- modificar lib/features/share_audio/data/repositories/share_audio_repository_impl.dart — `forceRelay` y paso de la política.
- modificar lib/features/share_audio/presentation/providers/share_audio_repository_provider.dart — pasa la bandera de la voz.
- modificar test/features/share_audio/data/share_audio_fakes.dart — dobles registran la política.
- modificar test/features/share_audio/data/share_audio_channel_test.dart — canal con y sin política.
- modificar test/features/share_audio/data/share_audio_sender_test.dart — oferta con relé.
- modificar test/features/share_audio/data/share_audio_listener_test.dart — respuesta con relé.
- modificar android/app/src/main/kotlin/com/frecu/frecu/ShareAudioLinks.kt — configuration acepta la política.
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt — lee el argumento y lo pasa.
- modificar android/app/src/main/kotlin/com/frecu/frecu/ShareAudioReceiver.kt — recibe y pasa la política.

## Tareas

- [x] T1: Dart, política por el canal y pruebas
  - files: lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart, lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart, lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, lib/features/share_audio/presentation/providers/share_audio_repository_provider.dart, test/features/share_audio/data/share_audio_fakes.dart, test/features/share_audio/data/share_audio_channel_test.dart, test/features/share_audio/data/share_audio_sender_test.dart, test/features/share_audio/data/share_audio_listener_test.dart
  - ac: AC3, AC4
  - verify: flutter test test/features/share_audio
- [x] T2: Kotlin aplica la política
  - files: android/app/src/main/kotlin/com/frecu/frecu/ShareAudioLinks.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt, android/app/src/main/kotlin/com/frecu/frecu/ShareAudioReceiver.kt
  - ac: AC3
  - verify: flutter build apk --debug

## Cierre

### Resumen

Con `FRECU_FORCE_RELAY` el provider de audio compartido crea los datasources con `iceTransportPolicy: 'relay'`; el canal lo lleva en `createOffer` y `createAnswer` y Kotlin (`ShareAudioLinks.configuration`) aplica `IceTransportsType.RELAY`. Sin la bandera el canal no lleva el parámetro. Pruebas AC3 y AC4 del canal; `flutter analyze` limpio y `flutter build apk --debug` compila.

### Desviaciones

- La política vive en los datasources (constructor) y no en `ShareAudioRepositoryImpl`: el repositorio quedaba en 511 líneas (máximo 500).
- iOS (`ShareAudioReceiver.swift`) queda fuera: el corte superaba el máximo de 2 módulos. iOS ignora la clave hasta el corte nuevo.

### Decisiones

- Parámetro opcional del canal, solo presente con la bandera.

### Pendientes

- Corte nuevo de la épica: aplicar `.relay` en `ShareAudioReceiver.swift`.
- Probar en teléfonos reales con TURN (el nativo no se prueba en simulador).
