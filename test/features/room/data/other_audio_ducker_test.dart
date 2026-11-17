// Mientras suena una voz de la frecu se pide bajar a las demás apps una sola
// vez; tras la última voz se sueltan con una espera, y al salir enseguida.
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/other_audio_ducker.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _MockAudioSession extends Mock implements AudioSessionDataSource {}

class _MockPeers extends Mock implements PeerConnectionDataSource {}

const _release = Duration(milliseconds: 40);

Future<void> _wait([Duration duration = const Duration(milliseconds: 80)]) =>
    Future<void>.delayed(duration);

void main() {
  group('OtherAudioDucker', () {
    late List<bool> calls;
    late OtherAudioDucker ducker;

    setUp(() {
      calls = [];
      ducker = OtherAudioDucker(
        (duck) async => calls.add(duck),
        release: _release,
      );
    });

    tearDown(() => ducker.release());

    test('AC2: varias voces piden bajar una sola vez y la última las suelta '
        'tras la espera', () async {
      ducker
        ..update(true)
        ..update(true);
      await pumpEventQueue();
      expect(calls, [true]);

      ducker.update(false);
      await pumpEventQueue();
      expect(calls, [true]);

      await _wait();
      expect(calls, [true, false]);
    });

    test('AC2: una voz que vuelve antes de la espera no las suelta', () async {
      ducker.update(true);
      await pumpEventQueue();
      ducker.update(false);
      await _wait(const Duration(milliseconds: 10));
      ducker.update(true);
      await _wait();

      expect(calls, [true]);
    });

    test(
      'AC3: soltar al salir es inmediato y no deja espera pendiente',
      () async {
        ducker
          ..update(true)
          ..update(false);
        await ducker.release();
        expect(calls, [true, false]);

        await _wait();
        expect(calls, [true, false]);
      },
    );

    test('AC2: un fallo al bajar no rompe las siguientes voces', () async {
      final failing = OtherAudioDucker((duck) async {
        calls.add(duck);
        throw StateError('no focus');
      }, release: _release);

      await (failing..update(true)).release();

      expect(calls, [true, false]);
    });
  });

  group('VoiceRepositoryImpl', () {
    late _MockSignaling signaling;
    late _MockAudioSession audio;
    late _MockPeers peers;
    late StreamController<SignalingMessage> messages;
    late List<bool> ducks;
    late VoiceRepositoryImpl voice;

    setUp(() {
      signaling = _MockSignaling();
      audio = _MockAudioSession();
      peers = _MockPeers();
      messages = StreamController<SignalingMessage>.broadcast();
      ducks = [];
      when(() => signaling.messages).thenAnswer((_) => messages.stream);
      when(() => signaling.connectionState)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => audio.devicesStream)
          .thenAnswer((_) => const Stream<Set<AudioDevice>>.empty());
      when(() => audio.webRtcDeviceChanges)
          .thenAnswer((_) => const Stream<void>.empty());
      when(audio.deactivate).thenAnswer((_) async {});
      when(() => audio.duckOthers(any())).thenAnswer((invocation) async {
        ducks.add(invocation.positionalArguments.first as bool);
      });
      when(peers.reset).thenAnswer((_) async {});
      when(peers.dispose).thenAnswer((_) async {});
      voice = VoiceRepositoryImpl(
        audioSessionDataSource: audio,
        peerConnectionDataSource: peers,
        signalingClientDataSource: signaling,
        isAndroid: false,
        duckRelease: _release,
      );
    });

    tearDown(() async {
      await voice.dispose();
      await messages.close();
    });

    Future<void> talk(String peerId, {required bool speaking}) async {
      messages.add(
        SignalingMessage.talkState(peerId: peerId, isSpeaking: speaking),
      );
      await pumpEventQueue();
    }

    test('AC2: mientras hablan pares de la frecu se baja una vez y se suelta '
        'tras la espera del último', () async {
      await talk('ana', speaking: true);
      await talk('leo', speaking: true);
      await talk('ana', speaking: false);
      await _wait();
      expect(ducks, [true]);

      await talk('leo', speaking: false);
      expect(ducks, [true]);
      await _wait();
      expect(ducks, [true, false]);
    });

    test('AC3: al salir de la frecu se suelta enseguida', () async {
      await talk('ana', speaking: true);

      await voice.leaveMesh();

      expect(ducks, [true, false]);
      await _wait();
      expect(ducks, [true, false]);
    });
  });
}
