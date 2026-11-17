// AC1: CUANDO `initializeAudio` terminó sin micrófono y se llama `startTalking` ENTONCES devuelve un fallo de audio, `watchIsTalking` sigue en `false`, no se habilita el micrófono ni se anuncia `talk_state`.
// AC2: CUANDO abrir el micrófono lanza una excepción al empezar a transmitir ENTONCES `startTalking` devuelve un fallo y el estado de habla queda en `false`.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _MockAudioSession extends Mock implements AudioSessionDataSource {}

class _MockPeerConnections extends Mock implements PeerConnectionDataSource {}

/// Libera [voice] fuera del tiempo falso de `testWidgets`.
Future<void> _release(WidgetTester tester, VoiceRepositoryImpl voice) =>
    tester.runAsync(voice.dispose);

void main() {
  late _MockSignaling signaling;
  late _MockAudioSession audio;
  late _MockPeerConnections peers;
  late bool hasMicrophone;
  late List<bool> enabledCalls;
  late List<bool> announced;
  late List<bool> mutedAnnounced;
  late bool throwOnEnable;

  setUpAll(() {
    registerFallbackValue(const SignalingMessage.ping(timestamp: 0));
  });

  setUp(() {
    signaling = _MockSignaling();
    audio = _MockAudioSession();
    peers = _MockPeerConnections();
    hasMicrophone = true;
    enabledCalls = [];
    announced = [];
    mutedAnnounced = [];
    throwOnEnable = false;
    when(() => signaling.messages).thenAnswer((_) => const Stream.empty());
    when(() => signaling.connectionState)
        .thenAnswer((_) => const Stream.empty());
    when(() => audio.devicesStream).thenAnswer((_) => const Stream.empty());
    when(audio.activate).thenAnswer((_) async {});
    when(audio.deactivate).thenAnswer((_) async {});
    when(() => audio.setSpeakerphoneOn(any())).thenAnswer((_) async {});
    when(() => peers.attach(any())).thenReturn(null);
    when(() => peers.prepareMedia(capture: any(named: 'capture')))
        .thenAnswer((_) async {});
    when(() => peers.hasMicrophone).thenAnswer((_) => hasMicrophone);
    when(peers.dispose).thenAnswer((_) async {});
    when(peers.reset).thenAnswer((_) async {});
    when(
      () => peers.announceTalkState(
        speaking: any(named: 'speaking'),
        muted: any(named: 'muted'),
      ),
    ).thenAnswer((invocation) {
      announced.add(invocation.namedArguments[#speaking] as bool);
      mutedAnnounced.add(invocation.namedArguments[#muted] as bool? ?? false);
    });
    when(
      () => peers.setMicrophoneEnabled(
        enabled: any(named: 'enabled'),
        muted: any(named: 'muted'),
        announce: any(named: 'announce'),
      ),
    ).thenAnswer((invocation) {
      final enabled = invocation.namedArguments[#enabled] as bool;
      if (enabled && throwOnEnable) throw StateError('sin pista');
      enabledCalls.add(enabled);
      final announce = invocation.namedArguments[#announce] as bool? ?? true;
      if (announce) announced.add(enabled);
    });
  });

  Future<VoiceRepositoryImpl> joined(WidgetTester tester) async {
    final voice = VoiceRepositoryImpl(
      audioSessionDataSource: audio,
      peerConnectionDataSource: peers,
      signalingClientDataSource: signaling,
      permissionRequester: () async => true,
      isAndroid: false,
    );
    await voice.joinMesh(localPeerId: 'me', peerIds: const []);
    await tester.pump();
    return voice;
  }

  Future<List<bool>> talkingOf(
    WidgetTester tester,
    VoiceRepositoryImpl voice,
  ) async {
    final values = <bool>[];
    final sub = voice.watchIsTalking().listen(values.add);
    addTearDown(sub.cancel);
    await tester.pump();
    return values;
  }

  testWidgets('AC1: sin micrófono capturado, PTT falla sin transmitir ni '
      'anunciar', (tester) async {
    hasMicrophone = false;
    final voice = await joined(tester);
    final init = await voice.initializeAudio();
    expect(init.isFailure, isTrue);
    final talking = await talkingOf(tester, voice);
    announced.clear();

    final result = await voice.startTalking();
    await tester.pump();

    expect(result.isFailure, isTrue);
    expect(result.failureOrNull, const Failure.audio());
    expect(talking, isNot(contains(true)));
    expect(enabledCalls, isNot(contains(true)));
    expect(announced, isNot(contains(true)));
    await _release(tester, voice);
  });

  testWidgets('AC1: sin micrófono capturado, abrir el micrófono en Abierto '
      'también falla', (tester) async {
    hasMicrophone = false;
    final voice = await joined(tester);
    await voice.initializeAudio();
    await voice.setTalkMode(TalkMode.openMic);
    final talking = await talkingOf(tester, voice);
    announced.clear();

    final result = await voice.startTalking();
    await tester.pump();

    expect(result.isFailure, isTrue);
    expect(talking, isNot(contains(true)));
    expect(enabledCalls, isNot(contains(true)));
    expect(announced, isNot(contains(true)));
    await _release(tester, voice);
  });

  testWidgets('AC1: con micrófono capturado, PTT transmite como siempre', (
    tester,
  ) async {
    final voice = await joined(tester);
    expect((await voice.initializeAudio()).isSuccess, isTrue);
    final talking = await talkingOf(tester, voice);

    final result = await voice.startTalking();
    await tester.pump();

    expect(result.isSuccess, isTrue);
    expect(talking.last, isTrue);
    expect(enabledCalls, contains(true));
    await _release(tester, voice);
  });

  testWidgets('AC2: si abrir el micrófono lanza, startTalking falla y el '
      'estado de habla queda en false', (tester) async {
    throwOnEnable = true;
    final voice = await joined(tester);
    final talking = await talkingOf(tester, voice);

    final result = await voice.startTalking();
    await tester.pump();

    expect(result.isFailure, isTrue);
    expect(talking, isNot(contains(true)));

    // El estado de habla interno también quedó en «sin transmitir»: al
    // pasar a Abierto se anuncia silenciado, no abierto.
    throwOnEnable = false;
    mutedAnnounced.clear();
    await voice.setTalkMode(TalkMode.openMic);
    await tester.pump();
    expect(mutedAnnounced, [true]);
    expect(talking, isNot(contains(true)));
    await _release(tester, voice);
  });
}
