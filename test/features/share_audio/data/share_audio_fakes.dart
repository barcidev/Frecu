// Fakes del canal `frecu/share_audio`, de la señalización, de la frecu y de
// la voz para las pruebas del repositorio del audio compartido.
import 'dart:async';

import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/data/repositories/share_audio_repository_impl.dart';
import 'package:mocktail/mocktail.dart';

/// SDP mínimo con Opus, para ver lo que agrega `tuneOpusMusic`.
String opusSdp(String tag) =>
    'v=0\r\n'
    'o=- $tag 2 IN IP4 127.0.0.1\r\n'
    's=-\r\n'
    'm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n'
    'a=rtpmap:111 opus/48000/2\r\n'
    'a=fmtp:111 minptime=10\r\n';

/// Captura falsa: guarda cada llamada como texto.
class FakeCapture extends Fake implements ShareAudioCaptureDataSource {
  final List<String> calls = [];
  final Map<String, String> localOffers = {};
  bool isSupported = true;
  bool grant = true;

  /// Si está, el permiso queda abierto hasta que la prueba lo responda.
  Completer<bool>? permission;

  @override
  Future<bool> supported() async => isSupported;

  @override
  Future<bool> start() async {
    calls.add('start');
    return permission?.future ?? grant;
  }

  @override
  Future<String> createOffer(
    String peerId,
    List<Map<String, Object?>> iceServers,
  ) async {
    calls.add('createOffer $peerId ${iceServers.length}');
    return opusSdp('offer-$peerId');
  }

  @override
  Future<void> setLocalOffer(String peerId, String sdp) async {
    calls.add('setLocalOffer $peerId');
    localOffers[peerId] = sdp;
  }

  @override
  Future<void> setRemoteAnswer(String peerId, String sdp) async =>
      calls.add('setRemoteAnswer $peerId $sdp');

  @override
  Future<void> setSending({required bool enabled}) async =>
      calls.add('setSending $enabled');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> addIce(
    String peerId, {
    required String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) async => calls.add('addIce $peerId $candidate');

  @override
  Future<void> closePeer(String peerId) async => calls.add('closePeer $peerId');
}

/// Receptor falso: guarda cada llamada y los volúmenes pedidos.
class FakeReceiver extends Fake implements SharedAudioReceiverDataSource {
  final List<String> calls = [];
  final List<double> volumes = [];
  final Map<String, String> localAnswers = {};

  @override
  Future<String> createAnswer(
    String peerId,
    String sdp,
    List<Map<String, Object?>> iceServers,
  ) async {
    calls.add('createAnswer $peerId ${iceServers.length}');
    return opusSdp('answer-$peerId');
  }

  @override
  Future<void> setLocalAnswer(String peerId, String sdp) async {
    calls.add('setLocalAnswer $peerId');
    localAnswers[peerId] = sdp;
  }

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> addIce(
    String peerId, {
    required String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) async => calls.add('addIce $peerId $candidate');

  @override
  Future<void> closePeer(String peerId) async => calls.add('closePeer $peerId');
}

/// Frecu falsa: id propio, participantes y estado.
class FakeRooms extends Fake implements RoomRepository {
  FakeRooms(this.localId, this.participants);

  String? localId;
  List<Participant> participants;
  final StreamController<RoomStatus> status =
      StreamController<RoomStatus>.broadcast();

  @override
  String? get localParticipantId => localId;

  @override
  Stream<List<Participant>> watchParticipants() => Stream.value(participants);

  @override
  Stream<RoomStatus> watchStatus() => status.stream;
}

/// Voz falsa: quién habla y el modo propio.
class FakeVoice extends Fake implements VoiceRepository {
  final StreamController<Set<String>> speakingPeers =
      StreamController<Set<String>>.broadcast();
  final StreamController<bool> talking = StreamController<bool>.broadcast();
  final StreamController<TalkMode> mode =
      StreamController<TalkMode>.broadcast();
  final StreamController<bool> voiceDetected =
      StreamController<bool>.broadcast();

  @override
  Stream<Set<String>> watchSpeakingPeers() => speakingPeers.stream;

  @override
  Stream<bool> watchIsTalking() => talking.stream;

  @override
  Stream<TalkMode> watchTalkMode() => mode.stream;

  @override
  Stream<bool> watchVoiceDetected() => voiceDetected.stream;
}

/// Señalización falsa.
class MockSignaling extends Mock implements SignalingClientDataSource {}

/// El repositorio con sus fakes.
class ShareAudioHarness {
  /// Arma el repositorio como [localId] en una frecu con [peers] (incluido
  /// el propio).
  ShareAudioHarness({
    String localId = 'peer_1',
    List<String> peers = const ['peer_0', 'peer_1', 'peer_2'],
    Duration fadeOver = Duration.zero,
    Duration fadeStep = const Duration(milliseconds: 10),
  }) : rooms = FakeRooms(localId, [
         for (final id in peers) Participant(id: id, displayName: id),
       ]) {
    when(() => signaling.messages).thenAnswer((_) => incoming.stream);
    when(() => signaling.isConnected).thenAnswer((_) => connected);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      sent.add(invocation.positionalArguments.single as SignalingMessage);
    });
    repository = ShareAudioRepositoryImpl(
      capture: capture,
      receiver: receiver,
      events: events.stream,
      signaling: signaling,
      rooms: rooms,
      voice: voice,
      iceServers: () => iceServers,
      fadeOver: fadeOver,
      fadeStep: fadeStep,
    );
  }

  final MockSignaling signaling = MockSignaling();
  final StreamController<SignalingMessage> incoming =
      StreamController<SignalingMessage>.broadcast();
  final StreamController<ShareAudioEvent> events =
      StreamController<ShareAudioEvent>.broadcast();
  final FakeCapture capture = FakeCapture();
  final FakeReceiver receiver = FakeReceiver();
  final FakeVoice voice = FakeVoice();
  final FakeRooms rooms;
  final List<SignalingMessage> sent = [];
  final List<Map<String, Object?>> iceServers = [
    {
      'urls': ['stun:stun.example:3478'],
    },
  ];
  bool connected = true;
  late final ShareAudioRepositoryImpl repository;

  /// Registra el valor de reemplazo de `send`; va en `setUpAll`.
  static void registerFallbacks() =>
      registerFallbackValue(const SignalingMessage.ping(timestamp: 0));

  /// Deja correr lo pendiente.
  Future<void> flush() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Mensajes enviados de un tipo.
  List<T> sentOf<T extends SignalingMessage>() => sent.whereType<T>().toList();

  Future<void> dispose() async {
    await repository.dispose();
    await incoming.close();
    await events.close();
    await rooms.status.close();
    await voice.speakingPeers.close();
    await voice.talking.close();
    await voice.mode.close();
    await voice.voiceDetected.close();
  }
}
