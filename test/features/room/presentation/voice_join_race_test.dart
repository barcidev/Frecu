// AC7: CUANDO se sale de una frecu por internet, o se entra a otra, mientras se piden las credenciales TURN ENTONCES la voz no entra a la malla con el id viejo, no captura el micrófono y no cierra los enlaces de la frecu nueva (prueba con credenciales que llegan tarde).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/network/domain/repositories/wifi_join_repository.dart';
import 'package:frecu/features/network/presentation/providers/network_provider.dart';
import 'package:frecu/features/room/data/datasources/turn_credentials_datasource.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockRooms extends Mock implements RoomRepository {}

class _MockVoice extends Mock implements VoiceRepository {}

class _MockWifiJoin extends Mock implements WifiJoinRepository {}

/// Punto de encuentro que contesta cuando la prueba lo decide.
class _SlowTurn extends TurnCredentialsDataSource {
  final List<String> asked = [];
  final List<Completer<List<IceServer>>> answers = [];

  @override
  Future<List<IceServer>> fetch(String internetId) {
    asked.add(internetId);
    final answer = Completer<List<IceServer>>();
    answers.add(answer);
    return answer.future;
  }
}

const _turn = [
  IceServer.cloudflareStun,
  IceServer(
    urls: ['turn:turn.cloudflare.com:3478?transport=udp'],
    username: 'u1',
    credential: 'c1',
  ),
];

Room _room(String internetId) => Room(
  id: 'room_$internetId',
  name: 'Ruta 40',
  hostAddress: '',
  port: 0,
  accessCode: '1234',
  createdAt: DateTime(2026, 12, 2),
  internetId: internetId,
);

void main() {
  late _MockRooms rooms;
  late _MockVoice voice;
  late _MockWifiJoin wifi;
  late _SlowTurn turn;
  late ProviderContainer container;
  String? localId;

  setUp(() {
    rooms = _MockRooms();
    voice = _MockVoice();
    wifi = _MockWifiJoin();
    turn = _SlowTurn();
    localId = null;

    when(() => rooms.localParticipantId).thenAnswer((_) => localId);
    when(() => rooms.watchParticipants()).thenAnswer(
      (_) => Stream.value([
        const Participant(id: 'peer_1', displayName: 'Andrés', isHost: true),
        if (localId case final id?) Participant(id: id, displayName: 'Ana'),
      ]),
    );
    when(rooms.leaveRoom).thenAnswer((_) async {
      localId = null;
      return const Result<void>.success(null);
    });
    when(wifi.release).thenAnswer((_) async {});
    when(
      () => voice.joinMesh(
        localPeerId: any(named: 'localPeerId'),
        peerIds: any(named: 'peerIds'),
        iceServers: any(named: 'iceServers'),
      ),
    ).thenAnswer((_) async {});
    when(voice.leaveMesh).thenAnswer((_) async {});
    when(() => voice.setInBackground(any())).thenReturn(null);

    container = ProviderContainer.test(
      overrides: [
        roomRepositoryProvider.overrideWithValue(rooms),
        voiceRepositoryProvider.overrideWithValue(voice),
        wifiJoinRepositoryProvider.overrideWithValue(wifi),
        turnCredentialsProvider.overrideWithValue(turn),
      ],
    );
  });

  /// Entra a la frecu por internet [internetId] como [id]; las credenciales
  /// TURN quedan pendientes.
  Future<void> join(String internetId, String id) async {
    when(
      () => rooms.joinInternetRoom(
        internetId: internetId,
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async {
      localId = id;
      return Result.success(_room(internetId));
    });
    await container
        .read(roomNotifierProvider.notifier)
        .joinInternetRoom(
          internetId: internetId,
          accessCode: '1234',
          displayName: 'Ana',
        );
    await pumpEventQueue();
  }

  void verifyNeverJoined(String id) => verifyNever(
    () => voice.joinMesh(
      localPeerId: id,
      peerIds: any(named: 'peerIds'),
      iceServers: any(named: 'iceServers'),
    ),
  );

  test('AC7: si se sale mientras llegan las credenciales TURN, la voz no '
      'entra a la malla', () async {
    await join('ruta40', 'peer_2');
    expect(turn.asked, ['ruta40']);

    await container.read(roomNotifierProvider.notifier).leaveRoom();
    turn.answers.single.complete(_turn);
    await pumpEventQueue();

    verify(voice.leaveMesh).called(1);
    verifyNeverJoined('peer_2');
    expect(container.read(roomNotifierProvider), isNull);
  });

  test('AC7: si se entra a otra frecu, las credenciales tardías de la '
      'anterior no unen la voz con el id viejo', () async {
    await join('ruta40', 'peer_2');
    await container.read(roomNotifierProvider.notifier).leaveRoom();

    await join('cumbre', 'peer_7');
    expect(turn.asked, ['ruta40', 'cumbre']);
    turn.answers.last.complete(_turn);
    await pumpEventQueue();

    // Llegan las de la frecu anterior cuando la nueva ya tiene su malla.
    turn.answers.first.complete(_turn);
    await pumpEventQueue();

    verify(
      () => voice.joinMesh(
        localPeerId: 'peer_7',
        peerIds: ['peer_1'],
        iceServers: _turn,
      ),
    ).called(1);
    verifyNeverJoined('peer_2');
  });

  test('AC7: si al reconectar cambió el id mientras llegaban, la voz entra '
      'con el id nuevo', () async {
    await join('ruta40', 'peer_2');

    localId = 'peer_5';
    turn.answers.single.complete(_turn);
    await pumpEventQueue();

    verify(
      () => voice.joinMesh(
        localPeerId: 'peer_5',
        peerIds: ['peer_1'],
        iceServers: _turn,
      ),
    ).called(1);
    verifyNeverJoined('peer_2');
  });

  test('AC7: si la frecu terminó mientras llegaban (sin id local), la voz '
      'no entra', () async {
    await join('ruta40', 'peer_2');

    localId = null;
    turn.answers.single.complete(_turn);
    await pumpEventQueue();

    verifyNever(
      () => voice.joinMesh(
        localPeerId: any(named: 'localPeerId'),
        peerIds: any(named: 'peerIds'),
        iceServers: any(named: 'iceServers'),
      ),
    );
  });
}
