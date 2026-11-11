---
kind: standard
epic: 20261111-ecualizar-el-audio-compartido-con-firma-tipo
slice: C3
---

# Ecualizador en el render de iOS (`ShareAudioReceiver.swift` aplica la curva de la salida real y el limitador antes del nodo, con los biquads de `AppDelegate.swift`, y su parte de `docs/audio.md`)

## Objetivo

En un iPhone, el audio compartido que se oye pasa en el render de `StereoPlayoutDevice`, antes del `AVAudioSourceNode`, por la curva tipo Bose de su salida real (altavoz/auricular del teléfono o audífonos) y un limitador suave estéreo enlazado, y cambia de curva sin clics al cambiar de salida o de volumen. Así `setTone` (C1) deja de responder «no implementado» en iOS.

## Fuera de alcance

- Android (C2) y la curva o su envío en Dart (C1).
- Cambiar la cadena de la voz: `WindFilter` y `VoiceEq` conservan la misma curva, el mismo limitador y los mismos valores; solo se reorganiza el código para compartir `Biquad` y `SoftLimiter`.
- Cambiar el `volume` del nodo, la sesión de audio, la ruta o el estéreo de la recepción.
- Oír y medir la curva en un iPhone real (prueba manual de AC6, queda pendiente).

## Supuestos

- A1: La salida real se lee de `AVAudioSession.sharedInstance().currentRoute.outputs` al crear el dispositivo y con cada `AVAudioSession.routeChangeNotification` (fuera del hilo de render). Es `builtIn` si no hay salidas o si todas son `.builtInSpeaker` o `.builtInReceiver` (el auricular del teléfono, como dicen la A2 de la épica y el contrato `setTone` de `docs/audio.md`); con cualquier otra (cable, Bluetooth HFP/A2DP/LE, USB, AirPlay, carro) es `headphones`.
  - impacto: alto
- A2: El render del nodo corre a 48 kHz (formato fijo del `AVAudioSourceNode`); los coeficientes RBJ se calculan en Swift con esa frecuencia.
- A3: El hilo de render no asigna memoria ni espera un lock: las curvas y la salida se guardan bajo un `os_unfair_lock` (en memoria reservada una vez) que el hilo principal toma en `setTone` y el de la notificación al cambiar de ruta; el render solo hace `os_unfair_lock_trylock` al empezar cada llamada y, si está ocupado, sigue con el objetivo que ya tenía y lo vuelve a intentar en la siguiente. Las bandas se copian a búferes propios reservados en `init` (como mucho 8 por curva).
  - impacto: alto
- A4: Sin clics (A6 de la épica): cada 128 muestras (2,7 ms) el render acerca cada parámetro a su objetivo con una constante de tiempo de 50 ms (dB y Q en lineal, frecuencia en escala logarítmica, pre-ganancia en dB) y re-sintoniza los biquads conservando su estado; cuando la diferencia es despreciable se fija al objetivo y deja de recalcular. La primera curva se aplica sin transición. Si las dos curvas no tienen los mismos filtros en el mismo orden, el cambio es inmediato. Antes de la primera curva el audio solo pasa por el limitador.
- A5: El limitador es el de la voz (`SoftLimiter`), en escala ±1 y enlazado en estéreo: una envolvente con el pico de los dos canales y la misma ganancia en ambos; ataque 1 ms, liberación 80 ms, umbral −3 dBFS, techo −1 dBFS, doblez `tanh`. El `volume` del nodo sigue después.

## Criterios de aceptación

- AC6: CUANDO se oye el audio compartido en un iPhone ENTONCES el render de `StereoPlayoutDevice` aplica, antes del nodo, la pre-ganancia y los filtros de la curva de su salida real (`builtIn` en el altavoz o el auricular del teléfono, `headphones` en cualquier otra) y el limitador estéreo enlazado; `setTone` responde `null` (y un error `bad_args` si la curva no es válida); CUANDO se cambia de altavoz a audífonos (o al revés) o se mueve el volumen ENTONCES la curva cambia sin clics; la voz suena igual que antes.
  - test: manual

## Diseño

- **`AppDelegate.swift`.** `Biquad` deja de ser `fileprivate`, sus coeficientes pasan a `var` y gana `lowShelf` y `highShelf` (recetario RBJ con Q), `enum BiquadKind { highPass, lowShelf, peaking, highShelf }` con `Biquad.make(kind, hz, sampleRate, q, gainDb)` (frecuencia acotada por debajo de Nyquist y Q positivo) y `retune(to:)`, que copia los coeficientes de otro biquad conservando el estado. El limitador de `VoiceEq` pasa a `struct SoftLimiter(sampleRate, fullScale, thresholdDb, ceilingDb)` con `gain(level)` (envolvente de pico) y `fold(sample)` (`tanh` hacia el techo); `VoiceEq` lo usa con −3 / −0,3 dBFS a ±32768, con las mismas operaciones que hoy.
- **`ShareAudioEq.swift` (nuevo, igual que `ShareAudioEq.kt`).** `enum SharedAudioOutput { builtIn, headphones }` con `current()` desde `AVAudioSession`; `ToneCurve.parse(_:)` convierte el mapa del canal (`{preGainDb, bands: [{filter, hz, q, db}]}`) o devuelve `nil`. `final class ShareAudioEq`: `setTone(builtIn:headphones:)` y `setOutput(_:)` escriben bajo el lock; `process(left:right:frames:)` en el render: `trylock` → copia el objetivo si cambió → por bloques de 128: acercar parámetros y re-sintonizar → pre-ganancia → biquads por canal → `SoftLimiter` enlazado (−3 / −1 dBFS a ±1).
- **`ShareAudioReceiver.swift`.** `StereoPlayoutDevice` crea el `ShareAudioEq` (48 kHz), lee la salida al iniciar y con `routeChangeNotification` (`queue: nil`), y se lo pasa a `PlayoutRenderer`, que llama a `eq.process` sobre `left`/`right` de cada tramo tras convertir de Int16. `handle` atiende `setTone`.
- **Proyecto.** `ShareAudioEq.swift` entra en el grupo `Runner` y en la fase `Sources` de `project.pbxproj`.
- **Docs.** `docs/audio.md`: la ecualización en el render de iOS dentro del apartado del audio compartido en iPhone.

## Archivos

- modificar ios/Runner/AppDelegate.swift — `Biquad` compartido con estantes, fábrica por tipo y `retune`; `SoftLimiter` extraído de `VoiceEq` sin cambiar su resultado.
- crear ios/Runner/ShareAudioEq.swift — ecualizador estéreo del audio compartido: curvas, salida, interpolación y limitador, sin asignaciones ni bloqueos en el render.
- modificar ios/Runner/ShareAudioReceiver.swift — `setTone` en el canal, salida real con `routeChangeNotification` y el ecualizador en el render antes del nodo.
- modificar ios/Runner.xcodeproj/project.pbxproj — añadir `ShareAudioEq.swift` al target `Runner`.
- modificar docs/audio.md — la ecualización del audio compartido en iOS.

## Tareas

- [x] T1: `Biquad` y `SoftLimiter` compartidos, `ShareAudioEq` en el render de iOS y `setTone` en el canal
  - files: ios/Runner/AppDelegate.swift, ios/Runner/ShareAudioEq.swift, ios/Runner/ShareAudioReceiver.swift, ios/Runner.xcodeproj/project.pbxproj, docs/audio.md
  - ac: AC6
  - verify: flutter build ios --simulator --debug --no-codesign

## Riesgos

- R1: Re-sintonizar biquads en forma directa I con coeficientes que cambian puede dar un pequeño salto — pasos cada 2,7 ms con constante de 50 ms; si se oye, bajar el bloque o subir la constante.
- R2: Si `trylock` falla muchas veces seguidas (escrituras continuas), la curva tarda un tramo más en llegar — las escrituras son breves y poco frecuentes (volumen y ruta).
- R3: La pre-ganancia de −6 dB baja el audio compartido respecto a hoy (R3 de la épica) — se compensa con el volumen propio y se ajusta tras oírlo.
- R4: Editar `project.pbxproj` a mano — se replica la entrada de `ShareAudioReceiver.swift` con ids nuevos y lo comprueba la compilación.

## Cierre

### Resumen

En iOS, `setTone` ya está implementado: `ShareAudioEq.swift` (nuevo, en el target `Runner`) guarda las dos curvas y el render de `StereoPlayoutDevice`, tras convertir de Int16 y antes del nodo, aplica la de la salida real (`currentRoute` al crear el dispositivo y con `routeChangeNotification`): pre-ganancia → filtros RBJ por canal → `SoftLimiter` enlazado en estéreo (−3 / −1 dBFS a ±1). Cada 128 muestras acerca los parámetros con 50 ms y re-sintoniza conservando el estado; el render no asigna ni espera (`os_unfair_lock` con `trylock`, búferes reservados en `init`). `Biquad` gana estantes, `make` por tipo y `retune`; `SoftLimiter` sale de `VoiceEq` con las mismas operaciones. Compila con `flutter build ios --simulator --debug --no-codesign`.

### Desviaciones

- Ninguna.

### Decisiones

- El auricular del teléfono (`.builtInReceiver`) usa la curva `builtIn`, como la A2 de la épica y el contrato `setTone`, no la de audífonos.
- Interpolación por bloques de 128 muestras dentro de cada tramo del render en lugar de una vez por tramo, para pasos más pequeños.
- Un `setTone` con una curva no válida responde `bad_args` y no cambia nada.

### Pendientes

- AC6 a mano: oír en un iPhone real la curva y el limitador en altavoz, cable y Bluetooth, sin clics al cambiar de salida o de volumen, y la voz igual que antes.
- `AppDelegate.swift` (380) y `ShareAudioReceiver.swift` (422) pasan de 300 líneas: valorar archivos propios para la cadena de la voz y el dispositivo de reproducción.
