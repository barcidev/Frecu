import 'package:freezed_annotation/freezed_annotation.dart';

part 'store_update.freezed.dart';

/// Lo que dice la tienda de la versión instalada.
@freezed
abstract class StoreUpdate with _$StoreUpdate {
  /// Crea el estado; por defecto, sin versión nueva.
  const factory StoreUpdate({
    /// Hay una versión nueva (o una inmediata a medias).
    @Default(false) bool available,

    /// La tienda permite la actualización inmediata.
    @Default(false) bool immediateAllowed,

    /// La tienda permite la actualización flexible.
    @Default(false) bool flexibleAllowed,

    /// Una actualización flexible ya se descargó y espera instalarse.
    @Default(false) bool downloaded,
  }) = _StoreUpdate;
}

/// Cómo terminó una petición de actualización.
enum StoreUpdateOutcome {
  /// La persona aceptó (en la flexible, la descarga terminó).
  accepted,

  /// La persona cerró la hoja o la pantalla de la tienda.
  denied,

  /// La tienda no pudo actualizar.
  failed,
}
