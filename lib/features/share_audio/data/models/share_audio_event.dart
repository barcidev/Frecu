import 'package:freezed_annotation/freezed_annotation.dart';

part 'share_audio_event.freezed.dart';

/// Evento del canal nativo `frecu/share_audio/events`.
@freezed
sealed class ShareAudioEvent with _$ShareAudioEvent {
  /// Candidato ICE propio del enlace del audio compartido con [peerId], de
  /// envío o de recepción.
  const factory ShareAudioEvent.ice({
    required String peerId,
    required String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) = ShareAudioIceEvent;

  /// Nivel de la captura propia, de 0 a 1.
  const factory ShareAudioEvent.level(double value) = ShareAudioLevelEvent;

  /// Android detuvo la captura: su aviso, «Detener» en la notificación o el
  /// servicio de la frecu se paró.
  const factory ShareAudioEvent.stopped() = ShareAudioStoppedEvent;
}

/// Lee un evento crudo del canal (`{type, …}`); nulo si no se reconoce.
ShareAudioEvent? parseShareAudioEvent(Object? raw) {
  if (raw is! Map) return null;
  switch (raw['type']) {
    case 'ice':
      final peerId = raw['peerId'];
      final candidate = raw['candidate'];
      if (peerId is! String || candidate is! String) return null;
      final mid = raw['sdpMid'];
      final index = raw['sdpMLineIndex'];
      return ShareAudioEvent.ice(
        peerId: peerId,
        candidate: candidate,
        sdpMid: mid is String ? mid : null,
        sdpMLineIndex: index is num ? index.toInt() : null,
      );
    case 'level':
      final value = raw['value'];
      if (value is! num) return null;
      return ShareAudioEvent.level(value.toDouble().clamp(0.0, 1.0));
    case 'stopped':
      return const ShareAudioEvent.stopped();
    default:
      return null;
  }
}
