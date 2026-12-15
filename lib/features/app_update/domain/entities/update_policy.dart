import 'package:freezed_annotation/freezed_annotation.dart';

part 'update_policy.freezed.dart';

/// Cómo ofrecer las versiones nuevas de la tienda, según la configuración
/// remota (`GET /config`: `update_prompt_enabled` y `update_forced`).
@freezed
abstract class UpdatePolicy with _$UpdatePolicy {
  /// Crea la política; por defecto ofrece la versión nueva sin forzarla.
  const factory UpdatePolicy({
    /// Si se ofrecen las versiones nuevas.
    @Default(true) bool promptEnabled,

    /// `true`: actualización inmediata, que bloquea la app hasta instalarla;
    /// `false`: flexible, que se puede cerrar.
    @Default(false) bool forced,
  }) = _UpdatePolicy;
}
