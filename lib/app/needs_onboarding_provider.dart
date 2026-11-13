import 'package:frecu/features/permissions/presentation/pages/permissions_page.dart';
import 'package:frecu/features/permissions/presentation/providers/onboarding_permissions_provider.dart';
import 'package:frecu/features/permissions/presentation/providers/onboarding_provider.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'needs_onboarding_provider.g.dart';

/// Paso inicial del recorrido de la primera vez al abrir la app, o `null` si ya
/// no hace falta (hay nombre guardado y el recorrido se completó).
///
/// Sin nombre guardado empieza en la bienvenida; con nombre guardado y sin
/// completar el recorrido consulta una vez los permisos y entra directo al paso
/// de permisos si falta alguno por conceder (`!allGranted`). No vuelve a abrir
/// el recorrido una vez completado: Android nunca informa «negado para siempre»
/// al consultar, así que un permiso negado parecería siempre por pedir.
@riverpod
Future<OnboardingStep?> initialOnboardingStep(Ref ref) async {
  final preferences = await ref.watch(preferencesProvider.future);
  if (preferences.displayName == null) return OnboardingStep.welcome;
  if (await ref.watch(onboardingCompletedProvider.future)) return null;
  final permissions = await ref.watch(onboardingPermissionsProvider.future);
  return permissions.allGranted
      ? OnboardingStep.welcome
      : OnboardingStep.permissions;
}
