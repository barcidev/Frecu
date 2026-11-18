// AC1: CUANDO se crea un enlace de voz ENTONCES su configuración lleva `audioJitterBufferMaxPackets: 50` y `audioJitterBufferFastAccelerate: true`, además de `iceServers`, `sdpSemantics` y `iceTransportPolicy: relay` si se fuerza el relevo.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/voice_peer_configuration.dart';

void main() {
  const turn = [
    {'urls': 'turn:turn.example:3478', 'username': 'u', 'credential': 'c'},
  ];

  test('AC1: el enlace de voz acota el búfer de jitter a 1 s y lo vacía '
      'rápido', () {
    final config = voicePeerConfiguration(iceServers: turn);
    expect(voiceJitterBufferMaxPackets, 50);
    expect(config['audioJitterBufferMaxPackets'], 50);
    expect(config['audioJitterBufferFastAccelerate'], isTrue);
    expect(config['iceServers'], turn);
    expect(config['sdpSemantics'], 'unified-plan');
    expect(config.containsKey('iceTransportPolicy'), isFalse);
  });

  test('AC1: con el relevo forzado solo usa candidatos TURN', () {
    final config = voicePeerConfiguration(
      iceServers: const [],
      forceRelay: true,
    );
    expect(config['iceTransportPolicy'], 'relay');
    expect(config['audioJitterBufferMaxPackets'], 50);
  });
}
