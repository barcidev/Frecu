import 'package:frecu/features/app_update/domain/entities/store_update.dart';

/// Contrato con la actualización dentro de la app de la tienda (Google
/// Play). Cada método puede lanzar: quien lo usa captura los errores.
abstract interface class StoreUpdater {
  /// Pregunta a la tienda; hay que llamarlo antes de pedir una
  /// actualización.
  Future<StoreUpdate> check();

  /// Abre la pantalla completa de la tienda, que bloquea la app hasta
  /// instalar la versión nueva.
  Future<StoreUpdateOutcome> performImmediate();

  /// Abre la hoja inferior de la tienda y espera a que termine la descarga.
  Future<StoreUpdateOutcome> startFlexible();

  /// Instala la versión descargada con [startFlexible]; reinicia la app.
  Future<void> completeFlexible();
}
