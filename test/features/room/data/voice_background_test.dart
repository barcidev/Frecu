// AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/repositories/link_quality_monitor.dart';
import 'package:frecu/features/room/data/repositories/voice_level_sampler.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _MockAudioSession extends Mock implements AudioSessionDataSource {}

class _MockPeerConnections extends Mock implements PeerConnectionDataSource {}

/// Lecturas de nivel en primer plano por cada medida de calidad.
final int _ticksPerLink =
    linkQualityInterval.inMicroseconds ~/ voiceLevelInterval.inMicroseconds;

void main() {
  group('VoiceRepositoryImpl en segundo plano', () {
    late _MockSignaling signaling;
    late _MockAudioSession audio;
    late _MockPeerConnections peers;
    late int levelReads;
    late int linkReads;

    setUp(() {
      signaling = _MockSignaling();
      audio = _MockAudioSession();
      peers = _MockPeerConnections();
      levelReads = 0;
      linkReads = 0;
      when(() => signaling.messages).thenAnswer((_) => const Stream.empty());
      when(() => signaling.connectionState)
          .thenAnswer((_) => const Stream.empty());
      when(() => audio.devicesStream).thenAnswer((_) => const Stream.empty());
      when(audio.deactivate).thenAnswer((_) async {});
      when(peers.dispose).thenAnswer((_) async {});
      when(peers.readVoiceLevels).thenAnswer((_) async {
        levelReads++;
        return (local: levelReads / 100, peers: const <String, double>{});
      });
      when(peers.readLinkStats).thenAnswer((_) async {
        linkReads++;
        return const <String, LinkSample>{};
      });
    });

    VoiceRepositoryImpl repository() => VoiceRepositoryImpl(
      audioSessionDataSource: audio,
      peerConnectionDataSource: peers,
      signalingClientDataSource: signaling,
      permissionRequester: () async => true,
    );

    testWidgets('AC2: en segundo plano lee los niveles cada 500 ms y no mide '
        'la calidad; al volver lee y mide al instante y sigue al ritmo de '
        'primer plano', (tester) async {
      final voice = repository();
      final levels = voice.watchLocalLevel().listen((_) {});
      final quality = voice.watchPeerQuality().listen((_) {});
      await tester.pump();

      await tester.pump(linkQualityInterval);
      expect(levelReads, _ticksPerLink);
      expect(linkReads, 1);

      voice.setInBackground(true);
      final before = levelReads;
      await tester.pump(const Duration(seconds: 5));
      expect(levelReads - before, 10);
      expect(linkReads, 1);

      voice.setInBackground(false);
      await tester.pump();
      expect(levelReads - before, 11);
      expect(linkReads, 2);
      await tester.pump(linkQualityInterval);
      expect(linkReads, 3);
      expect(levelReads - before, 11 + _ticksPerLink);

      unawaited(levels.cancel());
      unawaited(quality.cancel());
      await tester.runAsync(voice.dispose);
    });

    test('AC2: en segundo plano no se lee más a menudo que cada 500 ms', () {
      expect(backgroundVoiceLevelInterval, const Duration(milliseconds: 500));
    });
  });
}
