import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';

/// Envío del audio compartido por el canal `frecu/share_audio` (solo
/// Android 10 o más): permiso, captura del audio del teléfono y un enlace de
/// solo envío por persona, aparte de la voz. Los SDP vuelven sin ajustar.
class ShareAudioCaptureDataSource {
  /// Crea la fuente sobre el canal compartido.
  ShareAudioCaptureDataSource(this._channel, {this.iceTransportPolicy});

  /// `relay` fuerza solo candidatos de relevo (`FRECU_FORCE_RELAY`); `null`
  /// deja la política por defecto.
  final String? iceTransportPolicy;

  final ShareAudioChannel _channel;

  /// Si este teléfono puede compartir; falso si el canal no responde.
  Future<bool> supported() async {
    try {
      return await _channel.invoke<bool>('supported') ?? false;
    } on Object catch (e) {
      AppLogger.d('Share audio unavailable: $e');
      return false;
    }
  }

  /// Pide el permiso y empieza a captar: `true` si se concedió y arrancó (lo
  /// nativo ya pasó el servicio a `mediaProjection`), `false` si se canceló.
  Future<bool> start() async => await _channel.invoke<bool>('start') ?? false;

  /// Crea el enlace de solo envío con [peerId] y devuelve su oferta sin
  /// ajustar.
  Future<String> createOffer(
    String peerId,
    List<Map<String, Object?>> iceServers,
  ) async {
    final sdp = await _channel.invoke<String>('createOffer', {
      'peerId': peerId,
      'iceServers': iceServers,
      'iceTransportPolicy': ?iceTransportPolicy,
    });
    if (sdp == null) throw StateError('No share offer for $peerId');
    return sdp;
  }

  /// Pone la oferta propia, ya ajustada con `tuneOpusMusic`.
  Future<void> setLocalOffer(String peerId, String sdp) =>
      _channel.invoke<void>('setLocalOffer', {'peerId': peerId, 'sdp': sdp});

  /// Pone la respuesta de [peerId].
  Future<void> setRemoteAnswer(String peerId, String sdp) =>
      _channel.invoke<void>('setRemoteAnswer', {'peerId': peerId, 'sdp': sdp});

  /// Habilita o deshabilita la pista: sin ella se envía silencio.
  Future<void> setSending({required bool enabled}) =>
      _channel.invoke<void>('setSending', {'enabled': enabled});

  /// Enciende o apaga la escucha propia (monitor): encendida, lo nativo
  /// silencia el volumen multimedia (si no lo estaba) y reproduce la captura
  /// por el flujo de llamada con su volumen y su curva; apagada, devuelve el
  /// multimedia si lo silenció. [stop] también la apaga.
  Future<void> setMonitor({required bool enabled}) =>
      _channel.invoke<void>('setMonitor', {'enabled': enabled});

  /// Volumen (0..1) de la escucha propia; no cambia lo que se envía.
  Future<void> setMonitorVolume(double volume) => _channel.invoke<void>(
    'setMonitorVolume',
    {'volume': volume.clamp(0.0, 1.0)},
  );

  /// Curvas de la escucha propia, con el contrato de `setTone`
  /// ([toneArguments]).
  Future<void> setMonitorTone({
    required SharedAudioTone builtIn,
    required SharedAudioTone headphones,
  }) => _channel.invoke<void>(
    'setMonitorTone',
    toneArguments(builtIn: builtIn, headphones: headphones),
  );

  /// Cierra los enlaces de envío, la captura y la proyección; el servicio
  /// deja `mediaProjection`. No emite `stopped`.
  Future<void> stop() => _channel.invoke<void>('stop');

  /// Candidato de [peerId] para su enlace.
  Future<void> addIce(
    String peerId, {
    required String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) => _channel.invoke<void>('addIce', {
    'peerId': peerId,
    'candidate': candidate,
    'sdpMid': sdpMid,
    'sdpMLineIndex': sdpMLineIndex,
  });

  /// Cierra el enlace con [peerId].
  Future<void> closePeer(String peerId) =>
      _channel.invoke<void>('closePeer', {'peerId': peerId});
}
