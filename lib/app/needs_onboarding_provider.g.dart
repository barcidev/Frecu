// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'needs_onboarding_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Paso inicial del recorrido de la primera vez al abrir la app, o `null` si ya
/// no hace falta (hay nombre guardado y el recorrido se completó).
///
/// Sin nombre guardado empieza en la bienvenida; con nombre guardado y sin
/// completar el recorrido consulta una vez los permisos y entra directo al paso
/// de permisos si falta alguno por conceder (`!allGranted`). No vuelve a abrir
/// el recorrido una vez completado: Android nunca informa «negado para siempre»
/// al consultar, así que un permiso negado parecería siempre por pedir.

@ProviderFor(initialOnboardingStep)
final initialOnboardingStepProvider = InitialOnboardingStepProvider._();

/// Paso inicial del recorrido de la primera vez al abrir la app, o `null` si ya
/// no hace falta (hay nombre guardado y el recorrido se completó).
///
/// Sin nombre guardado empieza en la bienvenida; con nombre guardado y sin
/// completar el recorrido consulta una vez los permisos y entra directo al paso
/// de permisos si falta alguno por conceder (`!allGranted`). No vuelve a abrir
/// el recorrido una vez completado: Android nunca informa «negado para siempre»
/// al consultar, así que un permiso negado parecería siempre por pedir.

final class InitialOnboardingStepProvider
    extends
        $FunctionalProvider<
          AsyncValue<OnboardingStep?>,
          OnboardingStep?,
          FutureOr<OnboardingStep?>
        >
    with $FutureModifier<OnboardingStep?>, $FutureProvider<OnboardingStep?> {
  /// Paso inicial del recorrido de la primera vez al abrir la app, o `null` si ya
  /// no hace falta (hay nombre guardado y el recorrido se completó).
  ///
  /// Sin nombre guardado empieza en la bienvenida; con nombre guardado y sin
  /// completar el recorrido consulta una vez los permisos y entra directo al paso
  /// de permisos si falta alguno por conceder (`!allGranted`). No vuelve a abrir
  /// el recorrido una vez completado: Android nunca informa «negado para siempre»
  /// al consultar, así que un permiso negado parecería siempre por pedir.
  InitialOnboardingStepProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'initialOnboardingStepProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$initialOnboardingStepHash();

  @$internal
  @override
  $FutureProviderElement<OnboardingStep?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OnboardingStep?> create(Ref ref) {
    return initialOnboardingStep(ref);
  }
}

String _$initialOnboardingStepHash() =>
    r'f3913b0c7ebb940635249ebf86619b6273008350';
