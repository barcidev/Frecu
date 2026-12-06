import 'package:flutter/services.dart';
import 'package:frecu/core/logging/app_logger.dart';

/// Protege lo que se ve en pantalla mientras muestra algo secreto (el QR de
/// la invitación, con el código y la clave de la red), por los canales
/// nativos `frecu/secure_screen`.
///
/// - Android: [setSecure] pone `FLAG_SECURE` en la ventana: las capturas,
///   las grabaciones y la vista de recientes salen en negro.
/// - iOS no deja impedir capturas: [watchCaptured] avisa si la pantalla se
///   está grabando o duplicando (`UIScreen.isCaptured`) para ocultar el QR
///   mientras tanto. [setSecure] no hace nada.
///
/// Un fallo (p. ej. sin la parte nativa en pruebas) se registra y no rompe
/// nada.
class SecureScreen {
  /// Crea el protector; [invoke] y [capturedEvents] reemplazan a los
  /// canales en pruebas.
  SecureScreen({
    Future<Object?> Function(String method, Object? arguments)? invoke,
    this.capturedEvents,
  }) : _invoke = invoke ?? _channelInvoke;

  static const MethodChannel _methods = MethodChannel('frecu/secure_screen');
  static const EventChannel _capturedChannel = EventChannel(
    'frecu/secure_screen/captured',
  );

  final Future<Object?> Function(String method, Object? arguments) _invoke;

  /// Lecturas en crudo de la captura de pantalla; en pruebas reemplazan al
  /// canal.
  final Stream<Object?>? capturedEvents;

  static Future<Object?> _channelInvoke(String method, Object? arguments) =>
      _methods.invokeMethod<Object?>(method, arguments);

  /// Protege la ventana ([secure]) o la libera.
  Future<void> setSecure({required bool secure}) async {
    try {
      await _invoke('setSecure', secure);
    } on Object catch (e) {
      AppLogger.d('Secure screen unavailable: $e');
    }
  }

  /// `true` mientras la pantalla se graba o se duplica (solo iOS; en
  /// Android no emite). Empieza con el estado actual.
  Stream<bool> watchCaptured() =>
      (capturedEvents ?? _capturedChannel.receiveBroadcastStream())
          .where((raw) => raw is bool)
          .cast<bool>()
          .handleError((Object e) => AppLogger.d('Screen capture: $e'));
}
