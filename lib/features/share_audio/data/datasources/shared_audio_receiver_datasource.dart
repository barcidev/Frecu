import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';

/// Recepción del audio compartido por el canal `frecu/share_audio` (Android
/// e iOS): lo nativo crea un enlace de solo recepción en su propia fábrica y
/// lo reproduce en estéreo, aparte de la voz. Esta clase solo envuelve el
/// canal; los SDP vuelven sin ajustar.
class SharedAudioReceiverDataSource {
  /// Crea la fuente sobre el canal compartido.
  SharedAudioReceiverDataSource(this._channel, {this.iceTransportPolicy});

  /// `relay` fuerza solo candidatos de relevo (`FRECU_FORCE_RELAY`); `null`
  /// deja la política por defecto.
  final String? iceTransportPolicy;

  final ShareAudioChannel _channel;

  /// Crea el enlace con [peerId], pone su oferta [sdp] y devuelve la
  /// respuesta sin ajustar.
  Future<String> createAnswer(
    String peerId,
    String sdp,
    List<Map<String, Object?>> iceServers,
  ) async {
    final answer = await _channel.invoke<String>('createAnswer', {
      'peerId': peerId,
      'sdp': sdp,
      'iceServers': iceServers,
      'iceTransportPolicy': ?iceTransportPolicy,
    });
    if (answer == null) throw StateError('No share answer for $peerId');
    return answer;
  }

  /// Pone la respuesta propia, ya ajustada con `tuneOpusMusic`.
  Future<void> setLocalAnswer(String peerId, String sdp) =>
      _channel.invoke<void>('setLocalAnswer', {'peerId': peerId, 'sdp': sdp});

  /// Volumen de salida del audio compartido (0..1); las voces no cambian.
  Future<void> setVolume(double volume) =>
      _channel.invoke<void>('setVolume', {'volume': volume.clamp(0.0, 1.0)});

  /// Curvas de ecualización del audio compartido: [builtIn] para el altavoz
  /// o el auricular del teléfono y [headphones] para audífonos; lo nativo
  /// usa la de su salida real. Contrato: `setTone {builtIn: {preGainDb,
  /// bands: [{filter, hz, q, db}]}, headphones: …}`, con `filter` en
  /// `highPass`, `lowShelf`, `peaking` o `highShelf`.
  Future<void> setTone({
    required SharedAudioTone builtIn,
    required SharedAudioTone headphones,
  }) => _channel.invoke<void>('setTone', {
    'builtIn': _toneMap(builtIn),
    'headphones': _toneMap(headphones),
  });

  static Map<String, Object?> _toneMap(SharedAudioTone tone) => {
    'preGainDb': tone.preGainDb,
    'bands': [
      for (final band in tone.bands)
        {'filter': band.filter.name, 'hz': band.hz, 'q': band.q, 'db': band.db},
    ],
  };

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
