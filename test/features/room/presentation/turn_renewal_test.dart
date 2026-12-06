// AC9: CUANDO una frecu por internet cumple 3,5 h, o llega un `welcome` por internet, ENTONCES se piden credenciales TURN nuevas y los enlaces nuevos (reconexión, alguien que llega, la toma de la frecu) las usan sin rehacer los vivos (prueba con reloj falso).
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
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockRooms extends Mock implements RoomRepository {}

class _MockVoice extends Mock implements VoiceRepository {}

class _MockWifiJoin extends Mock implements WifiJoinRepository {}

/// Punto de encuentro que contesta cuando la prueba lo decide.
class _Turn extends TurnCredentialsDataSource {
  final List<Completer<List<IceServer>>> answers = [];

  @override
  Future<List<IceServer>> fetch(String internetId) {
    final answer = Completer<List<IceServer>>();
    answers.add(answer);
    return answer.future;
  }

  /// Contesta la última petición con las credenciales de [user].
  void reply(String user) => answers.last.complete(_servers(user));
}

List<IceServer> _servers(String user) => [
  IceServer.cloudflareStun,
  IceServer(
    urls: const ['turn:turn.cloudflare.com:3478?transport=udp'],
    username: user,
    credential: 'clave-$user',
  ),
];

/// Las credenciales de [user], comparadas por su contenido.
Matcher _isServers(String user) => isA<List<IceServer>>().having(
  (servers) => [for (final server in servers) (server.urls, server.username)],
  'servidores',
  [
    (const ['stun:stun.cloudflare.com:3478'], null),
    (const ['turn:turn.cloudflare.com:3478?transport=udp'], user),
  ],
);

Room _room({String? internetId}) => Room(
  id: 'room_1',
  name: 'Ruta 40',
  hostAddress: '192.168.1.10',
  port: 47800,
  accessCode: '1234',
  createdAt: DateTime(2026, 12, 2),
  internetId: internetId,
);

void main() {
  setUpAll(() => registerFallbackValue(<IceServer>[]));

  late _MockRooms rooms;
  late _MockVoice voice;
  late _MockWifiJoin wifi;
  late _Turn turn;
  late StreamController<RoomStatus> statuses;
  late ProviderContainer container;
  late List<List<IceServer>> used;
  String? localId;

  setUp(() {
    rooms = _MockRooms();
    voice = _MockVoice();
    wifi = _MockWifiJoin();
    turn = _Turn();
    statuses = StreamController<RoomStatus>.broadcast();
    used = [];
    localId = null;

    when(() => rooms.localParticipantId).thenAnswer((_) => localId);
    when(() => rooms.watchParticipants()).thenAnswer(
      (_) => Stream.value(const [
        Participant(id: 'peer_1', displayName: 'Andrés', isHost: true),
        Participant(id: 'peer_2', displayName: 'Ana'),
      ]),
    );
    // Como el repositorio real: primero el estado actual, luego los cambios.
    when(() => rooms.watchStatus()).thenAnswer((_) async* {
      yield const RoomStatus.connected();
      yield* statuses.stream;
    });
    when(rooms.leaveRoom).thenAnswer((_) async {
      localId = null;
      return const Result<void>.success(null);
    });
    when(
      () => rooms.joinInternetRoom(
        internetId: any(named: 'internetId'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async {
      localId = 'peer_2';
      return Result.success(_room(internetId: 'ruta40'));
    });
    when(
      () => rooms.joinRoom(
        hostAddress: any(named: 'hostAddress'),
        port: any(named: 'port'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async {
      localId = 'peer_2';
      return Result.success(_room());
    });
    when(wifi.release).thenAnswer((_) async {});
    when(() => wifi.route(any())).thenAnswer((_) async => true);
    when(
      () => voice.joinMesh(
        localPeerId: any(named: 'localPeerId'),
        peerIds: any(named: 'peerIds'),
        iceServers: any(named: 'iceServers'),
      ),
    ).thenAnswer((_) async {});
    when(voice.leaveMesh).thenAnswer((_) async {});
    when(() => voice.setInBackground(any())).thenReturn(null);
    when(() => voice.useIceServers(any())).thenAnswer((invocation) {
      used.add(invocation.positionalArguments.single as List<IceServer>);
    });

    container = ProviderContainer.test(
      overrides: [
        roomRepositoryProvider.overrideWithValue(rooms),
        voiceRepositoryProvider.overrideWithValue(voice),
        wifiJoinRepositoryProvider.overrideWithValue(wifi),
        turnCredentialsProvider.overrideWithValue(turn),
      ],
    );
  });

  tearDown(() => statuses.close());

  RoomNotifier notifier() => container.read(roomNotifierProvider.notifier);

  /// Entra a la frecu por internet con las credenciales `u1`.
  Future<void> joinInternet(WidgetTester tester) async {
    await notifier().joinInternetRoom(
      internetId: 'ruta40',
      accessCode: '1234',
      displayName: 'Ana',
    );
    await tester.pump();
    turn.reply('u1');
    await tester.pump();
    verify(
      () => voice.joinMesh(
        localPeerId: 'peer_2',
        peerIds: ['peer_1'],
        iceServers: any(named: 'iceServers', that: _isServers('u1')),
      ),
    ).called(1);
  }

  /// Sale de la frecu y suelta el contenedor: no queda ningún temporizador.
  Future<void> finish(WidgetTester tester) async {
    await notifier().leaveRoom();
    container.dispose();
    await tester.pump();
  }

  testWidgets('AC3: cada 10 min de una frecu por internet (las credenciales '
      'vencen en 15) se piden credenciales nuevas y la voz las usa', (
    tester,
  ) async {
    expect(turnRenewalInterval, const Duration(minutes: 10));
    await joinInternet(tester);

    await tester.pump(const Duration(minutes: 9));
    expect(turn.answers, hasLength(1));

    await tester.pump(const Duration(minutes: 1));
    expect(turn.answers, hasLength(2));
    turn.reply('u2');
    await tester.pump();
    expect(used, [_isServers('u2')]);

    await tester.pump(turnRenewalInterval);
    expect(turn.answers, hasLength(3));
    turn.reply('u3');
    await tester.pump();
    expect(used, [_isServers('u2'), _isServers('u3')]);

    await finish(tester);
  });

  testWidgets('AC9: cada welcome por internet pide credenciales nuevas', (
    tester,
  ) async {
    await joinInternet(tester);

    statuses.add(const RoomStatus.reconnecting(attempt: 1));
    await tester.pump();
    expect(turn.answers, hasLength(1));

    statuses.add(const RoomStatus.connected());
    await tester.pump();
    expect(turn.answers, hasLength(2));
    turn.reply('u2');
    await tester.pump();
    expect(used, [_isServers('u2')]);

    // La toma de la frecu también llega con su `welcome`.
    statuses
      ..add(const RoomStatus.connecting())
      ..add(const RoomStatus.connected());
    await tester.pump();
    expect(turn.answers, hasLength(3));
    turn.reply('u3');
    await tester.pump();
    expect(used, [_isServers('u2'), _isServers('u3')]);

    await finish(tester);
  });

  testWidgets('AC9: una renovación sin TURN no reemplaza las credenciales', (
    tester,
  ) async {
    await joinInternet(tester);

    await tester.pump(turnRenewalInterval);
    turn.answers.last.complete(const [IceServer.cloudflareStun]);
    await tester.pump();

    verifyNever(() => voice.useIceServers(any()));
    await finish(tester);
  });

  testWidgets('AC9: tras salir no se renueva ni llegan credenciales tardías', (
    tester,
  ) async {
    await joinInternet(tester);

    statuses.add(const RoomStatus.connected());
    await tester.pump();
    expect(turn.answers, hasLength(2));

    await notifier().leaveRoom();
    turn.reply('u2');
    await tester.pump(turnRenewalInterval * 2);
    statuses.add(const RoomStatus.connected());
    await tester.pump();

    expect(turn.answers, hasLength(2));
    verifyNever(() => voice.useIceServers(any()));
    await finish(tester);
  });

  testWidgets('AC9: en la red local no se piden credenciales', (tester) async {
    await notifier().joinRoom(
      hostAddress: '192.168.1.10',
      port: 47800,
      accessCode: '1234',
      displayName: 'Ana',
    );
    await tester.pump();
    statuses.add(const RoomStatus.connected());
    await tester.pump(turnRenewalInterval);

    expect(turn.answers, isEmpty);
    verifyNever(() => voice.useIceServers(any()));
    await finish(tester);
  });
}
