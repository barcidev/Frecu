---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C2
---

# Menos repintados en la sala sin cambiar el diseño (`VoiceState` con igualdad en `voice_provider.dart`, `select` en `room_page.dart` y la malla `room_mesh*.dart`, `FrLoop` en `reduced_motion.dart` con `TickerMode` y ciclo de vida, `RepaintBoundary` de los `MaskFilter.blur` de la sala, `ptt_core*.dart` formateado; pruebas de conteo de `build`)

## Objetivo

Que la frecu abierta gaste menos CPU y batería repintando: la pantalla de la frecu y la malla dejan de reconstruirse cuando llegan niveles de voz o una calidad de enlace igual a la anterior, los bucles de animación se paran cuando la sala no se ve, y las sombras difuminadas que no cambian dejan de repintarse con cada cuadro. Lo que se ve no cambia.

## Fuera de alcance

- Cambiar el aspecto o las animaciones de Portadora: solo cuándo se repinta, no qué se pinta.
- El ritmo del sondeo de niveles y calidad (C1), la notificación (C3), el Worker (C4, C5) y Crashlytics (C6).
- `MicControlSection` y el núcleo PTT siguen reconstruyéndose con el nivel propio (el bisel lo necesita); no se tocan aquí.
- Los `MaskFilter.blur` animados (halos, paquetes, brillo del bisel y del anillo): ya van detrás de su propio `RepaintBoundary` y cambian en cada cuadro. Los de fuera de la sala (vestíbulo, bienvenida, intro, transiciones, carátula de la notificación).
- El formato del resto de archivos (`app_router.dart`, permisos, pruebas): C7.

## Supuestos

- A1: Riverpod 3 solo notifica si el estado nuevo es distinto con `==`, así que dar a `VoiceState` igualdad por contenido basta para que asignar uno igual no avise a nadie.
  - impacto: alto
- A2: La `RoomPage` usa de `VoiceState` todo menos `isInitialized` y `availableAudioRoutes`; vigila con `select` una proyección sin esos dos campos. La calidad de enlace sí se ve (leyenda «señal débil»), así que la pantalla se reconstruye cuando cambia de verdad.
- A3: Los niveles de voz llegan a la malla por un `ValueListenable` (`liveLevels`) que la `RoomPage` alimenta con `ref.listen`, sin reconstruirse; con animación, la malla actualiza el nivel de sus nodos sin reconstruirse y su bucle lo pinta en el siguiente cuadro. Con movimiento reducido (sin bucle) la malla sí se reconstruye con cada nivel para mostrarlo a saltos, como hoy.
  - impacto: alto
- A4: `RoomMesh.levels` sigue existiendo y devuelve los niveles vigentes (los de `liveLevels` si los hay), para que las pruebas y usos actuales sigan igual.
- A5: «Sala tapada» = `TickerMode` apagado (la ruta de encima lo apaga en la de debajo). «Segundo plano» = `AppLifecycleState.hidden`, `paused` o `detached`; `inactive` sigue animando. Al reanudar, el tiempo del bucle sigue desde el último cuadro, sin sumar lo que estuvo parado.
- A6: Las sombras de `PttCoreFace` (`BoxShadow` de 60 y 40 de difuminado, que Flutter pinta con `MaskFilter.blur`) son las estáticas de la sala; se aíslan con un `RepaintBoundary` para que no se repinten cuando se repinta lo que las rodea.

## Criterios de aceptación

- AC3: CUANDO dos `VoiceState` tienen los mismos valores ENTONCES son iguales (`==` y `hashCode`, comparando conjuntos y mapas por contenido) y asignar uno igual no notifica a quienes lo vigilan.
- AC4: CUANDO cambian los niveles o la calidad sin cambiar lo que muestra la sala ENTONCES la `RoomPage` y la malla no se reconstruyen (prueba que cuenta los `build`), y lo que se ve es igual que antes.
- AC5: CUANDO la sala queda tapada por otra ruta, en un `TickerMode` apagado o con la app en segundo plano ENTONCES los `FrLoop` detienen su `Ticker` y lo reanudan al volver, sin saltos en la animación; las pinturas con `MaskFilter.blur` estáticas quedan detrás de un `RepaintBoundary` que no se repinta con cada tic.

## Diseño

- `VoiceState`: `operator ==` y `hashCode` a mano (`setEquals`/`mapEquals` y `Object.hashAllUnordered`), sin Freezed para no tocar `copyWith`.
- `RoomPage`: `ref.watch(voiceNotifierProvider.select(_shownVoice))`, donde `_shownVoice` copia el estado sin `isInitialized` ni `availableAudioRoutes`. Un `ValueNotifier<Map<String, double>>` de niveles se actualiza con `ref.listen` de `peerVoiceLevelsProvider` y `localVoiceLevelProvider` (`fireImmediately`) y se pasa a `RoomMesh(liveLevels: …)`; `voiceLevelsOf` (en `room_state.dart`) pasa a leer con `ref.read`.
- `RoomMesh`: parámetro `liveLevels`; el getter `levels` devuelve `liveLevels?.value ?? niveles fijos`. Al cambiar `liveLevels`, con bucle activo, reemplaza en su lista los nodos con su nivel nuevo (el pintor y las firmas lo leen en el siguiente cuadro); sin bucle (movimiento reducido o sin nodos) hace `setState`.
- `FrLoop`: corre solo si no hay movimiento reducido, `TickerMode.of(context)` está encendido y la app no está en segundo plano (`AppLifecycleListener`); al parar guarda el tiempo y al volver arranca desde él.
- `PttCore`: `RepaintBoundary` alrededor de `PttCoreFace` y `dart format` de `ptt_core.dart`.

## Archivos

- modificar lib/features/room/presentation/providers/voice_provider.dart — igualdad por contenido de `VoiceState`
- modificar lib/features/room/presentation/pages/room_page.dart — `select` del estado de voz y niveles por `ValueNotifier` sin reconstruir
- modificar lib/features/room/presentation/pages/room_state.dart — `voiceLevelsOf` lee sin vigilar
- modificar lib/features/room/presentation/widgets/room_mesh.dart — `liveLevels` y nivel de los nodos sin reconstruir
- modificar lib/core/design/motion/reduced_motion.dart — `FrLoop` con `TickerMode` y ciclo de vida
- modificar lib/features/room/presentation/widgets/ptt_core.dart — `RepaintBoundary` de la cara y formato
- crear test/features/room/presentation/voice_state_equality_test.dart — igualdad y no notificación de `VoiceState`
- crear test/core/design/motion/fr_loop_test.dart — el bucle se para y sigue sin saltos con `TickerMode` y ciclo de vida
- crear test/features/room/presentation/room_rebuilds_test.dart — conteo de `build` de la sala y la malla, y aislamiento de las sombras del núcleo

## Tareas

- [x] T1: Igualdad por contenido de `VoiceState`
  - files: lib/features/room/presentation/providers/voice_provider.dart, test/features/room/presentation/voice_state_equality_test.dart
  - ac: AC3
  - verify: flutter test test/features/room/presentation/voice_state_equality_test.dart
- [x] T2: `FrLoop` que se para con `TickerMode` y en segundo plano, y sombras del núcleo aisladas
  - files: lib/core/design/motion/reduced_motion.dart, lib/features/room/presentation/widgets/ptt_core.dart, test/core/design/motion/fr_loop_test.dart
  - ac: AC5
  - verify: flutter test test/core/design/motion test/features/room/presentation/ptt_core_test.dart
- [x] T3: Sala y malla sin reconstruirse con niveles ni calidad igual
  - files: lib/features/room/presentation/pages/room_page.dart, lib/features/room/presentation/pages/room_state.dart, lib/features/room/presentation/widgets/room_mesh.dart, test/features/room/presentation/room_rebuilds_test.dart
  - ac: AC4, AC5
  - verify: flutter test test/features/room/presentation

## Riesgos

- R1: Con niveles fuera del `build`, la malla podría dejar de mostrar un nivel — las pruebas actuales de `voice_level_mesh_test.dart` (firma y `RoomMesh.levels`) siguen verdes y la nueva comprueba que el nivel llega sin reconstruir.
- R2: Parar el `Ticker` al ocultarse podría dejar una animación congelada al volver — la prueba de `FrLoop` comprueba que sigue avanzando tras reanudar, desde el mismo tiempo.

## Cierre

### Resumen

`VoiceState` compara por contenido, así que un estado igual (la misma calidad o los mismos que hablan en objetos nuevos) ya no avisa. La `RoomPage` vigila con `select` solo la voz que muestra y lleva los niveles a la malla por un `ValueNotifier` (`listenManual`), sin reconstruirse; la malla (`RoomMesh.liveLevels`) los aplica a sus nodos sin reconstruirse y el bucle los pinta en el siguiente cuadro. `FrLoop` detiene su `Ticker` con `TickerMode` apagado y en segundo plano y sigue desde el mismo tiempo. La cara del núcleo PTT (sombras de 60 y 40 de difuminado) va detrás de un `RepaintBoundary`. `ptt_core.dart` queda formateado.

### Desviaciones

- La prueba de AC5 sobre las sombras cuenta las veces que se pinta la cara con `debugOnProfilePaint` en lugar de los contadores de `RenderRepaintBoundary`, que también suben cuando solo se compone la capa.
- Con movimiento reducido la malla sí se reconstruye con cada nivel (A3), para mostrarlo a saltos como antes.

### Decisiones

- Igualdad de `VoiceState` a mano (`setEquals`/`mapEquals`, `Object.hashAllUnordered`) y `@immutable`, sin Freezed.
- `RoomMesh.levels` sigue existiendo como getter de los niveles vigentes (parámetro privado con nombre `levels`), para no cambiar sus usos ni pruebas.
- Los `MaskFilter.blur` animados (halos, paquetes, bisel, anillo, firmas) ya tenían su `RepaintBoundary`; el único estático de la sala era la sombra de la cara del núcleo.

### Pendientes

- `MicControlSection` y el núcleo PTT siguen reconstruyéndose con cada nivel propio (el bisel lo usa); podría pasarse también por un `ValueListenable`.
- La malla vigila `locationSharingProvider` entero; con la ubicación compartida se reconstruye con cada lectura de GPS.
- Medir en teléfonos reales el ahorro (C9 de la épica).
