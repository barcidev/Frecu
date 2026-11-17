import 'package:flutter/services.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';

/// Argumentos de `setTone` y `setMonitorTone`: `{builtIn: {preGainDb, bands:
/// [{filter, hz, q, db}]}, headphones: …}`, con `filter` en `highPass`,
/// `lowShelf`, `peaking` o `highShelf`. [builtIn] es la curva del altavoz o
/// el auricular del teléfono y [headphones] la de audífonos; lo nativo usa la
/// de su salida real.
Map<String, Object?> toneArguments({
  required SharedAudioTone builtIn,
  required SharedAudioTone headphones,
}) => {'builtIn': _toneMap(builtIn), 'headphones': _toneMap(headphones)};

Map<String, Object?> _toneMap(SharedAudioTone tone) => {
  'preGainDb': tone.preGainDb,
  'bands': [
    for (final band in tone.bands)
      {'filter': band.filter.name, 'hz': band.hz, 'q': band.q, 'db': band.db},
  ],
};

/// Llamada a un método del canal nativo.
typedef ShareAudioInvoke = Future<Object?> Function(
  String method,
  Map<String, Object?>? arguments,
);

/// Canal nativo del audio compartido: MethodChannel `frecu/share_audio` y
/// EventChannel `frecu/share_audio/events`, uno solo para enviar y para
/// recibir (Android, `FrecuShareAudio.kt`; iOS, solo recepción,
/// `ShareAudioReceiver.swift`). Lo usan `ShareAudioCaptureDataSource` y
/// `SharedAudioReceiverDataSource`.
class ShareAudioChannel {
  /// Crea el canal; [invoke] y [events] reemplazan a los nativos en pruebas.
  ShareAudioChannel({ShareAudioInvoke? invoke, Stream<Object?>? events})
    : _invoke = invoke ?? _channelInvoke,
      _rawEvents = events;

  static const MethodChannel _methods = MethodChannel('frecu/share_audio');
  static const EventChannel _eventChannel = EventChannel(
    'frecu/share_audio/events',
  );

  final ShareAudioInvoke _invoke;
  final Stream<Object?>? _rawEvents;

  static Future<Object?> _channelInvoke(
    String method,
    Map<String, Object?>? arguments,
  ) => _methods.invokeMethod<Object?>(method, arguments);

  /// Llama a [method] con [arguments]; lanza lo que lance lo nativo.
  Future<T?> invoke<T>(
    String method, [
    Map<String, Object?>? arguments,
  ]) async => await _invoke(method, arguments) as T?;

  /// Eventos del canal, de envío y de recepción, con una sola suscripción
  /// nativa; los que no se reconocen se descartan.
  late final Stream<ShareAudioEvent> events =
      (_rawEvents ?? _eventChannel.receiveBroadcastStream())
          .map(parseShareAudioEvent)
          .where((event) => event != null)
          .cast<ShareAudioEvent>()
          .handleError((Object e) => AppLogger.d('Share audio events: $e'));
}
