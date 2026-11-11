---
kind: standard
epic: 20261111-ecualizar-el-audio-compartido-con-firma-tipo
slice: C1
---

# Curva tipo Bose en Dart puro y envío por el canal (`SharedAudioTone` en `lib/features/share_audio/domain/`, cálculo de las curvas del altavoz y de audífonos según el volumen elegido, `setTone` en `shared_audio_receiver_datasource.dart` y su envío desde `share_audio_repository_impl.dart`, pruebas `shared_audio_tone_test.dart` y `shared_audio_tone_channel_test.dart`, y el contrato `setTone` en `docs/audio.md`)

## Objetivo

Dart calcula la curva «tipo Bose» del audio compartido (altavoz del teléfono y audífonos, con loudness según el volumen elegido) y se la envía a lo nativo por `setTone` en el canal `frecu/share_audio`, con un contrato fijo y documentado que luego aplicarán Android (C2) e iOS (C3).

## Fuera de alcance

- El ecualizador nativo, el `AudioTrack` propio de Android y el render de iOS (C2 y C3): hasta entonces lo nativo responde «no implementado» y la llamada solo deja un aviso en el registro.
- Elegir la salida (altavoz o audífonos) en Dart: se envían las dos curvas y lo nativo usa la de su salida real.
- Cambiar `sharedAudioVolume`, `fadeIn`, la bajada al 25 % o el contrato `ShareAudioRepository`.
- UI, ajustes o interruptor de la ecualización.

## Supuestos

- A1: Los valores de la curva son los de A3 y A4 de la épica (pre-ganancia −6 dB; paso alto 20 Hz con audífonos y 120 Hz en el altavoz, Q 0,707; estante bajo +5 dB a 90 Hz con audífonos y +3 dB a 180 Hz en el altavoz, Q 0,7; campana −2 dB a 300 Hz, Q 1; campana −1,5 dB a 2,5 kHz, Q 1,4; estante alto +2 dB a 10 kHz, Q 0,7) y se ajustarán tras oírlos, cambiando solo las constantes.
  - impacto: alto
- A2: El paso alto lleva `db: 0` en el mapa: así todos los filtros tienen la misma forma `{filter, hz, q, db}` y lo nativo interpola filtro a filtro sin casos especiales.
- A3: La curva solo depende del volumen elegido ya recortado a 0..1 (`setVolume`), no del aplicado: silenciar, la bajada al hablar y la entrada suave no la reenvían.
- A4: Si lo nativo aún no implementa `setTone` (antes de C2 y C3, o el receptor falso de `share_audio_fakes.dart`), el fallo queda dentro de `_quietly` y no cambia el volumen ni el resto de la recepción.

## Criterios de aceptación

- AC1: CUANDO se calcula la curva con audífonos y el volumen al 100 % ENTONCES es pre-ganancia −6 dB, paso alto a 20 Hz, estante bajo +5 dB a 90 Hz (Q 0,7), campana −2 dB a 300 Hz (Q 1), campana −1,5 dB a 2,5 kHz (Q 1,4) y estante alto +2 dB a 10 kHz (Q 0,7), en ese orden; CUANDO es con el altavoz del teléfono ENTONCES el paso alto está a 120 Hz y el estante bajo a 180 Hz con +3 dB, y lo demás igual.
- AC2: CUANDO el volumen elegido es 30 % o menos ENTONCES el estante bajo suma +4 dB; CUANDO está entre 30 % y 100 % ENTONCES suma lo proporcional (p. ej. +2 dB al 65 %); CUANDO es 100 % ENTONCES no suma nada; el volumen fuera de 0..1 se recorta.
- AC3: CUANDO quien escucha empieza a oír el audio compartido ENTONCES se envía al canal `setTone` con las curvas del altavoz y de audífonos para su volumen elegido; CUANDO cambia el volumen elegido ENTONCES se reenvían; CUANDO alguien habla, se silencia o entra la entrada suave ENTONCES no se reenvían (solo cambia `setVolume`).
- AC4: CUANDO la fuente de recepción envía `setTone` ENTONCES el canal recibe `{builtIn: {preGainDb, bands}, headphones: {preGainDb, bands}}` con cada filtro como `{filter, hz, q, db}` (`filter` en `highPass`, `lowShelf`, `peaking`, `highShelf`).

## Diseño

- **Entidades (`domain/entities/shared_audio_tone.dart`).** `enum ToneFilter { highPass, lowShelf, peaking, highShelf }`, `enum SharedAudioOutput { builtIn, headphones }` y, con Freezed 3 (`abstract class … with _$…`), `ToneBand {filter, hz, q, db}` y `SharedAudioTone {preGainDb, bands}`.
- **Reglas puras (`domain/usecases/shared_audio_tone.dart`).** `sharedAudioLoudnessDb(volume)`: recorta a 0..1; 4 dB en ≤ 0,3 y lineal hasta 0 dB en 1 (`4 × (1 − v) / 0,7`). `sharedAudioTone(volume, {required output})`: los cinco filtros de AC1 en orden, con el loudness sumado al estante bajo. Constantes con nombre para cada valor (pre-ganancia, frecuencias, Q y dB por salida).
- **Canal (`SharedAudioReceiverDataSource.setTone({required builtIn, required headphones})`).** Invoca `setTone` con `{builtIn: {preGainDb, bands: [{filter: filter.name, hz, q, db}]}, headphones: …}`; la conversión a mapa vive en el datasource.
- **Repositorio (`ShareAudioRepositoryImpl`).** Guarda `_toneVolume`, el volumen elegido con el que envió la última curva. `_applyTone()` no hace nada sin recepción puesta (`_receiving` y `_fadeStart`) o con el mismo volumen; si no, envía con `_quietly` `setTone(builtIn: sharedAudioTone(_volume, output: builtIn), headphones: …)`. Se llama justo después de `_startFade()` al poner la respuesta y en `setVolume`. `_closeReceiver` olvida `_toneVolume` para reenviarla con el próximo enlace. `setMuted`, quién habla y la entrada suave no la llaman.
- **Docs.** `docs/audio.md` describe la curva, el loudness, cuándo se envía y el contrato exacto de `setTone` para C2 y C3.

## Archivos

- crear lib/features/share_audio/domain/entities/shared_audio_tone.dart — `ToneFilter`, `SharedAudioOutput`, `ToneBand` y `SharedAudioTone`.
- crear lib/features/share_audio/domain/entities/shared_audio_tone.freezed.dart — generado por build_runner.
- crear lib/features/share_audio/domain/usecases/shared_audio_tone.dart — `sharedAudioLoudnessDb`, `sharedAudioTone` y sus constantes.
- modificar lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart — `setTone` y su conversión a mapa.
- modificar lib/features/share_audio/data/repositories/share_audio_repository_impl.dart — envío de la curva al empezar a oír y al cambiar el volumen elegido.
- crear test/features/share_audio/domain/shared_audio_tone_test.dart — curvas y loudness (AC1, AC2).
- crear test/features/share_audio/data/shared_audio_tone_channel_test.dart — mapa de `setTone` en el canal y cuándo lo envía el repositorio (AC3, AC4).
- modificar docs/audio.md — curva, loudness y contrato `setTone`.

## Tareas

- [x] T1: Curva tipo Bose y loudness en Dart puro
  - files: lib/features/share_audio/domain/entities/shared_audio_tone.dart, lib/features/share_audio/domain/entities/shared_audio_tone.freezed.dart, lib/features/share_audio/domain/usecases/shared_audio_tone.dart, test/features/share_audio/domain/shared_audio_tone_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/share_audio/domain/shared_audio_tone_test.dart
- [x] T2: `setTone` en el canal, su envío desde el repositorio y el contrato en docs
  - files: lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart, lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, test/features/share_audio/data/shared_audio_tone_channel_test.dart, docs/audio.md
  - ac: AC3, AC4
  - verify: flutter test test/features/share_audio/data/shared_audio_tone_channel_test.dart test/features/share_audio/data/share_audio_listener_test.dart test/features/share_audio/data/share_audio_channel_test.dart

## Riesgos

- R1: El receptor falso aprobado (`FakeReceiver`) no implementa `setTone`: en `share_audio_listener_test.dart` la llamada falla dentro de `_quietly` y solo deja un aviso — se comprueba corriendo esas pruebas en T2 sin tocarlas.
- R2: Si C2 o C3 leyeran otras claves que las de este contrato, la curva no se aplicaría — el contrato queda exacto en `docs/audio.md` y fijado por `shared_audio_tone_channel_test.dart`.

## Cierre

### Resumen

Dart calcula la curva tipo Bose del audio compartido y la envía a lo nativo. `SharedAudioTone`, `ToneBand`, `ToneFilter` y `SharedAudioOutput` viven en `domain/entities/shared_audio_tone.dart`; `sharedAudioTone(volumen, output:)` y `sharedAudioLoudnessDb` en `domain/usecases/shared_audio_tone.dart`, con constantes con nombre. `SharedAudioReceiverDataSource.setTone` envía `{builtIn, headphones: {preGainDb, bands: [{filter, hz, q, db}]}}` y `ShareAudioRepositoryImpl` la manda al poner la respuesta y al cambiar el volumen elegido, nunca por silencio, bajada al hablar o entrada suave. El contrato quedó en `docs/audio.md` para C2 y C3.

### Desviaciones

- `SharedAudioTone` usa `@Freezed(makeCollectionsUnmodifiable: false)`, como `RoomSuccession`: con la lista inmodificable Freezed generaba un constructor `const` que no compila con este SDK.
- `share_audio_provider.g.dart` se regeneró (solo cambia su hash, porque el repositorio cambió).
- `docs/dominio.md` gana el término «Curva del audio compartido».

### Decisiones

- La curva se envía justo después de `_startFade()` (con `_fadeStart` puesto), así no sale antes de que exista el enlace de recepción nativo.
- El paso alto lleva `db: 0` para que todos los filtros tengan la misma forma en el canal.
- Las pruebas del repositorio usan un `ToneReceiver` que extiende el `FakeReceiver` aprobado, sin tocarlo.

### Pendientes

- `share_audio_repository_impl.dart` queda en 499 líneas de código (máximo 500): el próximo cambio que lo toque debe dividirlo por responsabilidad (p. ej. sacar el volumen y la curva de quien oye).
- Mientras no lleguen C2 (Android) y C3 (iOS), lo nativo responde «no implementado» a `setTone` y el audio suena sin ecualizar.
