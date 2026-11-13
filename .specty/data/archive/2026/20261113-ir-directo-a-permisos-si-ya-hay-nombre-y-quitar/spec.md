---
kind: standard
---

# Ir directo a permisos si ya hay nombre guardado

## Objetivo

Al abrir la app con un nombre ya guardado pero sin haber completado el recorrido de primera vez y con permisos pendientes por pedir, la app debe abrir directamente en el paso de permisos en lugar de empezar en la bienvenida (P78).

## Fuera de alcance

- Modificar la lógica cuando el recorrido ya se completó (`onboardingCompleted == true`): sigue abriendo directo el inicio (`LobbyRoute`), incluso si hay permisos negados o pendientes.
- Cambiar el flujo cuando ya hay nombre guardado, el recorrido no se completó y todos los permisos ya están concedidos (`allGranted == true`).
- Eliminar `PermissionsGuard` (P80).

## Supuestos

- A1: Al entrar directo a `PermissionsPage` en el paso de permisos (`OnboardingStep.permissions`), el navegador interno arranca únicamente con ese paso y sin botón Atrás (`onBack: null`), ya que no hay paso previo en la pila.
- A2: «Falta pedir algún permiso» equivale a `!permissions.allGranted` en `OnboardingPermissionsState`, reutilizando la comprobación existente del proveedor de permisos del recorrido.

## Criterios de aceptación

- AC1: CUANDO se abre la app con nombre guardado, sin haber completado el recorrido y con al menos un permiso sin conceder (`!allGranted`) ENTONCES abre directamente `PermissionsStep` («03 / 03», sin botón Atrás) sin pasar por `WelcomeStep` ni `NameStep`.
- AC2: CUANDO se abre `PermissionsRoute(initialStep: OnboardingStep.permissions)` y el usuario concede o completa los permisos y toca Continuar ENTONCES el recorrido se marca completado y navega a `LobbyRoute` como única pantalla.
- AC3: CUANDO se abre la app sin nombre guardado, o con nombre guardado y todos los permisos concedidos sin completar el recorrido ENTONCES sigue abriendo `WelcomeStep` como hasta ahora.

## Diseño

- `OnboardingStep` (`welcome`, `name`, `permissions`) en `lib/features/permissions/presentation/pages/permissions_page.dart`, pasado como parámetro opcional `initialStep = OnboardingStep.welcome` en `PermissionsPage`.
- `PermissionsStep.onBack` pasa a ser `VoidCallback?` para omitir el botón Atrás en `OnboardingTopLine` cuando `PermissionsPage` arranca directo en `OnboardingStep.permissions`.
- `lib/app/needs_onboarding_provider.dart` expone `initialOnboardingStep` (`Future<OnboardingStep?>`): devuelve `OnboardingStep.welcome` si `displayName == null`, `null` si el recorrido ya se completó, y si no, lee una vez `onboardingPermissionsProvider` devolviendo `OnboardingStep.permissions` cuando `!permissions.allGranted` o `OnboardingStep.welcome` cuando `permissions.allGranted`.
- `lib/app/app.dart` lee una sola vez `initialOnboardingStepProvider` con `listenManual` y navega a `PermissionsRoute(initialStep: step)` cuando no es `null`.

## Archivos

- modificar lib/features/permissions/presentation/widgets/permissions_step.dart — hacer `onBack` opcional (`VoidCallback?`).
- modificar lib/features/permissions/presentation/pages/permissions_page.dart — añadir `OnboardingStep` e `initialStep` en `PermissionsPage`.
- modificar lib/app/router/app_router.gr.dart — regenerar rutas con `build_runner` para `PermissionsRouteArgs`.
- modificar lib/app/needs_onboarding_provider.dart — decidir el paso inicial (`OnboardingStep?`) consultando `onboardingPermissionsProvider` cuando hay nombre y no se completó el recorrido.
- modificar lib/app/needs_onboarding_provider.g.dart — regenerar provider con `build_runner`.
- modificar lib/app/app.dart — usar `initialOnboardingStepProvider` en `_firstRoute` para abrir `PermissionsRoute(initialStep: step)`.
- modificar test/app/first_open_test.dart — añadir prueba de entrada directa al paso de permisos cuando ya hay nombre y faltan permisos.
- modificar test/features/permissions/presentation/permissions_step_test.dart — añadir prueba de `PermissionsPage` arrancando directo en `OnboardingStep.permissions`.

## Tareas

- [x] T1: Añadir `initialStep` a `PermissionsPage`, hacer `onBack` opcional en `PermissionsStep` y regenerar `app_router.gr.dart`
  - files: lib/features/permissions/presentation/widgets/permissions_step.dart, lib/features/permissions/presentation/pages/permissions_page.dart, lib/app/router/app_router.gr.dart, test/features/permissions/presentation/permissions_step_test.dart
  - ac: AC2
  - verify: dart run build_runner build -d && flutter analyze lib/features/permissions lib/app/router && flutter test test/features/permissions/presentation/permissions_step_test.dart
- [x] T2: Decidir el paso inicial de onboarding en `needs_onboarding_provider.dart` y `app.dart`
  - files: lib/app/needs_onboarding_provider.dart, lib/app/needs_onboarding_provider.g.dart, lib/app/app.dart, test/app/first_open_test.dart
  - ac: AC1, AC3
  - verify: dart run build_runner build -d && flutter analyze lib/app && flutter test test/app/first_open_test.dart

## Cierre

### Resumen

Se añadió `OnboardingStep` e `initialStep` (por defecto `OnboardingStep.welcome`) en `PermissionsPage`, se hizo opcional `onBack` en `PermissionsStep` para omitir el botón Atrás al entrar directo al paso de permisos, y se actualizó `initialOnboardingStepProvider` en `needs_onboarding_provider.dart` y `_firstRoute` en `app.dart` para abrir directamente `PermissionsRoute(initialStep: OnboardingStep.permissions)` cuando ya existe nombre guardado, el recorrido no se completó y faltan permisos (`!allGranted`).

### Desviaciones

- Al añadir `initialStep` a `PermissionsPage`, `auto_route_generator` generó `PermissionsRoute` sin constructor `const`, por lo que hubo que quitar `const` en `lib/app/router/guards/permissions_guard.dart` (ampliación de alcance S1 en T1), `lib/app/app.dart`, `test/features/permissions/presentation/name_step_test.dart` y `test/features/permissions/presentation/welcome_test.dart`.
- El cambio se restringió a `P78` (2 módulos) dejando `P80` fuera para evitar superar el límite de 2 módulos al incluir `lib/app/router/app_router.dart` y `lib/app/router/guards/permissions_guard.dart`.

### Decisiones

- Se mantuvo la entrada a `WelcomeStep` cuando ya hay nombre guardado, no se completó el recorrido y todos los permisos están concedidos (`allGranted == true`), preservando el criterio previo de `first_open_test.dart` (AC2).
- Al entrar directo a `OnboardingStep.permissions`, el navegador interno de `PermissionsPage` inicia únicamente con `_permissions` y `onBack: null`.

### Pendientes

- Queda pendiente `P80`: eliminar `PermissionsGuard` (`lib/app/router/guards/permissions_guard.dart`), su uso en `lib/app/router/app_router.dart` y la prueba obsoleta con `hasPermissions: false` en `test/app_test.dart` en un cambio aparte.
