// Escucha propia de quien comparte (cambio «Que quien comparte audio lo oiga
// como los receptores y con atenuación»): CUANDO alguien responde la oferta
// propia ENTONCES se enciende el monitor con la entrada suave y las curvas
// del 100 %; CUANDO alguien habla ENTONCES baja al 25 %; CUANDO no queda
// quien haya respondido o se deja de compartir ENTONCES se apaga; CUANDO se
// oye a otra persona ENTONCES el monitor no se toca.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/data/repositories/share_audio_repository_impl.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_tone.dart';
import 'package:mocktail/mocktail.dart';

import 'share_audio_fakes.dart';

/// Captura falsa que además guarda el monitor: cada llamada en `calls` (para
/// ver el orden), los volúmenes y las curvas.
class MonitorCapture extends FakeCapture {
  final List<double> volumes = [];
  final List<(SharedAudioTone, SharedAudioTone)> tones = [];

  @override
  Future<void> setMonitor({required bool enabled}) async =>
      calls.add('setMonitor $enabled');

  @override
  Future<void> setMonitorVolume(double volume) async {
    calls.add('setMonitorVolume');
    volumes.add(volume);
  }

  @override
  Future<void> setMonitorTone({
    required SharedAudioTone builtIn,
    required SharedAudioTone headphones,
  }) async {
    calls.add('setMonitorTone');
    tones.add((builtIn, headphones));
  }
}

/// Las dos curvas para el volumen elegido [volume].
(SharedAudioTone, SharedAudioTone) curvesAt(double volume) => (
  sharedAudioTone(volume, output: SharedAudioOutput.builtIn),
  sharedAudioTone(volume, output: SharedAudioOutput.headphones),
);

void main() {
  setUpAll(ShareAudioHarness.registerFallbacks);

  late MockSignaling signaling;
  late StreamController<SignalingMessage> incoming;
  late StreamController<ShareAudioEvent> events;
  late FakeRooms rooms;
  late FakeVoice voice;
  late MonitorCapture capture;
  late FakeReceiver receiver;
  late ShareAudioRepositoryImpl repository;
  var connected = true;

  void build({Duration fadeOver = Duration.zero}) {
    repository = ShareAudioRepositoryImpl(
      capture: capture,
      receiver: receiver,
      events: events.stream,
      signaling: signaling,
      rooms: rooms,
      voice: voice,
      iceServers: () => const [],
      fadeOver: fadeOver,
      fadeStep: const Duration(milliseconds: 5),
    );
  }

  setUp(() {
    connected = true;
    signaling = MockSignaling();
    incoming = StreamController<SignalingMessage>.broadcast();
    events = StreamController<ShareAudioEvent>.broadcast();
    rooms = FakeRooms('peer_1', [
      for (final id in ['peer_0', 'peer_1', 'peer_2'])
        Participant(id: id, displayName: id),
    ]);
    voice = FakeVoice();
    capture = MonitorCapture();
    receiver = FakeReceiver();
    when(() => signaling.messages).thenAnswer((_) => incoming.stream);
    when(() => signaling.isConnected).thenAnswer((_) => connected);
    when(() => signaling.send(any())).thenAnswer((_) {});
  });

  tearDown(() async {
    await repository.dispose();
    await incoming.close();
    await events.close();
    await rooms.status.close();
    await voice.speakingPeers.close();
    await voice.talking.close();
    await voice.mode.close();
    await voice.voiceDetected.close();
  });

  Future<void> flush() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> share() async {
    final result = await repository.start();
    expect(result.isSuccess, isTrue);
    await flush();
  }

  Future<void> answer(String peerId) async {
    incoming.add(
      SignalingMessage.shareAnswer(
        from: peerId,
        to: 'peer_1',
        sdp: 'answer-$peerId',
      ),
    );
    await flush();
  }

  /// Las llamadas del monitor, en orden.
  List<String> monitorCalls() =>
      capture.calls.where((c) => c.startsWith('setMonitor')).toList();

  int count(String call) => capture.calls.where((c) => c == call).length;

  test('AC1: sin respuestas no se enciende; con la primera se enciende, '
      'suena al 100 % y envía las curvas una vez', () async {
    build();
    await share();
    expect(monitorCalls(), isEmpty);

    await answer('peer_0');
    expect(monitorCalls(), [
      'setMonitor true',
      'setMonitorVolume',
      'setMonitorTone',
    ]);
    expect(capture.volumes, [1.0]);
    expect(capture.tones, [curvesAt(1)]);

    await answer('peer_2');
    expect(count('setMonitor true'), 1);
    expect(capture.tones, hasLength(1));
    expect(receiver.volumes, isEmpty);
  });

  test('AC1: la entrada suave sube el monitor de 0 a 1 sin reenviar '
      'curvas', () async {
    build(fadeOver: const Duration(milliseconds: 30));
    await share();
    await answer('peer_0');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await flush();

    expect(capture.volumes.first, closeTo(0, 0.2));
    expect(capture.volumes.length, greaterThan(2));
    expect(capture.volumes.last, 1);
    expect(capture.tones, [curvesAt(1)]);
  });

  test('AC2: baja al 25 % mientras alguien habla, también con la voz '
      'propia, sin reenviar curvas', () async {
    build();
    await share();
    await answer('peer_0');

    voice.speakingPeers.add({'peer_2'});
    await flush();
    expect(capture.volumes.last, 0.25);
    voice.speakingPeers.add(const {});
    await flush();
    expect(capture.volumes.last, 1);

    voice.mode.add(TalkMode.pushToTalk);
    voice.talking.add(true);
    await flush();
    expect(capture.volumes.last, 0.25);
    voice.talking.add(false);
    await flush();
    expect(capture.volumes.last, 1);

    voice.voiceDetected.add(true);
    await flush();
    expect(capture.volumes.last, 0.25);
    voice.voiceDetected.add(false);
    await flush();
    expect(capture.volumes.last, 1);

    expect(capture.tones, hasLength(1));
    expect(receiver.volumes, isEmpty);
  });

  test('AC3: el volumen y el silencio del audio ajeno no mueven el '
      'monitor', () async {
    build();
    await share();
    await answer('peer_0');

    await repository.setVolume(0.3);
    await repository.setMuted(muted: true);
    await flush();

    expect(capture.volumes, [1.0]);
    expect(capture.tones, [curvesAt(1)]);
    expect(receiver.volumes, isEmpty);
  });

  test('AC4: se apaga cuando se va el último que respondió y se enciende '
      'de nuevo con quien responde después', () async {
    build();
    await share();
    await answer('peer_0');
    await answer('peer_2');

    incoming.add(const SignalingMessage.peerLeft(peerId: 'peer_2'));
    await flush();
    expect(count('setMonitor false'), 0);

    incoming.add(const SignalingMessage.peerLeft(peerId: 'peer_0'));
    await flush();
    expect(count('setMonitor false'), 1);

    incoming.add(
      const SignalingMessage.peerJoined(
        participant: Participant(id: 'peer_3', displayName: 'Eva'),
      ),
    );
    await flush();
    await answer('peer_3');

    expect(count('setMonitor true'), 2);
    expect(capture.tones, [curvesAt(1), curvesAt(1)]);
  });

  test('AC4: al dejar de compartir se apaga una vez y antes de stop', () async {
    build();
    await share();
    await answer('peer_0');

    await repository.stop();
    await flush();

    expect(count('setMonitor false'), 1);
    expect(
      capture.calls.indexOf('setMonitor false'),
      lessThan(capture.calls.lastIndexOf('stop')),
    );
  });

  test('AC4: si otra persona comparte se apaga antes de stop', () async {
    build();
    await share();
    await answer('peer_0');

    incoming.add(
      const SignalingMessage.shareAudio(peerId: 'peer_0', active: true),
    );
    await flush();

    expect(count('setMonitor false'), 1);
    expect(capture.calls.last, 'stop');
  });

  test('AC4: al cerrarse la frecu se apaga antes de stop', () async {
    build();
    await share();
    await answer('peer_0');

    connected = false;
    rooms.status.add(const RoomStatus.closed(reason: 'host_left'));
    await flush();

    expect(count('setMonitor false'), 1);
    expect(capture.calls.last, 'stop');
  });

  test('AC6: al oír a otra persona suena el receptor y el monitor no se '
      'toca', () async {
    build();
    incoming
      ..add(const SignalingMessage.shareAudio(peerId: 'peer_0', active: true))
      ..add(
        SignalingMessage.shareOffer(
          from: 'peer_0',
          to: 'peer_1',
          sdp: opusSdp('offer-0'),
        ),
      );
    await flush();

    voice.speakingPeers.add({'peer_2'});
    await flush();

    expect(receiver.volumes, [1.0, 0.25]);
    expect(monitorCalls(), isEmpty);
  });
}
