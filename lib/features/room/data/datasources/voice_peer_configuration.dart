/// Paquetes como máximo en el búfer de jitter de la voz: con tramas Opus de
/// 20 ms, 1 s (el por defecto de WebRTC, 200, son 4 s). Tras un corte de
/// LTE el búfer subía de ~70 a ~590 ms y tardaba minutos en bajar.
const voiceJitterBufferMaxPackets = 50;

/// Configuración de un enlace de voz: [iceServers], plan unificado, solo
/// relevo si [forceRelay] y el búfer de jitter acotado a
/// [voiceJitterBufferMaxPackets], que se vacía rápido (`fastAccelerate`:
/// NetEq quita varias tramas seguidas al bajar el retardo). flutter_webrtc
/// lo lee en Android y en iOS. El audio compartido usa su propia fábrica
/// nativa y conserva su búfer.
Map<String, dynamic> voicePeerConfiguration({
  required List<Map<String, dynamic>> iceServers,
  bool forceRelay = false,
}) => {
  'iceServers': iceServers,
  'sdpSemantics': 'unified-plan',
  if (forceRelay) 'iceTransportPolicy': 'relay',
  'audioJitterBufferMaxPackets': voiceJitterBufferMaxPackets,
  'audioJitterBufferFastAccelerate': true,
};
