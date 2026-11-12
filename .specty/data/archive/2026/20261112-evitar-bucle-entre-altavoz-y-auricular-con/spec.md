---
kind: quick
---

# Evitar bucle entre altavoz y auricular con sensor de proximidad

## Objetivo

Cuando el sensor de proximidad acerca la mano o la oreja y apaga la pantalla, Android pausa la actividad y `RoomProximity` interpretaba eso como app en segundo plano: apagaba el sensor, soltaba el `wakeLock` y desincronizaba la ruta con `VoiceRepositoryImpl.setAudioRoute` (que además actualizaba `_activeAudioRoute` después de los `await` nativos y reaplicaba rutas viejas con `_reapplyRouteSoon`), provocando que el audio se quedara en auricular o entrara en un bucle repetitivo entre auricular y altavoz. Ahora el sensor no se desactiva por el apagado de pantalla de proximidad, ignora lecturas repetidas y `VoiceRepositoryImpl` actualiza la ruta activa de inmediato y encola los cambios nativos en serie.

## Archivos

- modificar lib/features/room/presentation/pages/room_proximity.dart — mantener el sensor activo cuando la pantalla se apaga por proximidad, ignorar lecturas repetidas y limpiar `_switched` al cambiar manualmente de ruta
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — actualizar `_activeAudioRoute` de inmediato y serializar la aplicación de rutas en el canal nativo sin reemitir en `_reapplyRouteSoon`
- modificar test/features/room/presentation/room_session_test.dart — probar que el apagado de pantalla por proximidad y el regreso manual o por sensor a altavoz no dejan la app en auricular ni entran en bucle

## Tareas

- [x] T1: Evitar bucle entre altavoz y auricular al apagarse la pantalla por proximidad o cambiar de ruta
  - files: lib/features/room/presentation/pages/room_proximity.dart, lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/presentation/room_session_test.dart
  - verify: flutter test test/features/room/presentation/room_session_test.dart test/features/room/data/voice_repository_test.dart test/features/room/data/voice_mesh_test.dart && flutter analyze

## Cierre

### Resumen

Mantener el sensor de proximidad activo cuando se apaga la pantalla por proximidad, ignorar lecturas repetidas y encolar los cambios de ruta de audio actualizando la ruta activa de inmediato
