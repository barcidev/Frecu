---
kind: quick
---

# Quitar PermissionsGuard sin uso

## Objetivo

Eliminar `PermissionsGuard` de `lib/app/router` porque la ruta inicial en producción la decide `deepLinkBuilder` en `lib/app/app.dart` y el guard ya no cumple ninguna función, junto con el caso obsoleto de `test/app_test.dart` que dependía de `hasPermissions: false`.

## Archivos

- borrar lib/app/router/guards/permissions_guard.dart — eliminar el guard obsoleto que ya no decide la navegación inicial.
- modificar lib/app/router/app_router.dart — quitar `PermissionsGuard` del constructor, del campo y de `LobbyRoute` (y el parámetro `guards` sin uso en `_route`).
- modificar test/app_test.dart — eliminar el test obsoleto con `PermissionsGuard(hasPermissions: false)` y sus imports sin uso.

## Tareas

- [x] T1: Eliminar PermissionsGuard del router y ajustar test/app_test.dart
  - files: lib/app/router/guards/permissions_guard.dart, lib/app/router/app_router.dart, test/app_test.dart
  - verify: flutter analyze && flutter test test/app_test.dart test/app/router_transitions_test.dart

## Cierre

### Resumen

Eliminado PermissionsGuard sin uso y su prueba obsoleta en test/app_test.dart
