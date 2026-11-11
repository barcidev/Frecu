import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';

/// Recepción del audio compartido por el canal `frecu/share_audio` (Android
/// e iOS): lo nativo crea un enlace de solo recepción en su propia fábrica y
/// lo reproduce en estéreo, aparte de la voz. Esta clase solo envuelve el
/// canal; los SDP vuelven sin ajustar.
class SharedAudioReceiverDataSource {
  /// Crea la fuente sobre el canal compartido.
  SharedAudioReceiverDataSource(this._channel);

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
