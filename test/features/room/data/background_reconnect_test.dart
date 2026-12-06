// AC1: CUANDO un invitado pierde el socket de la frecu y se agotan los intentos de la reconexión mientras la app no está a la vista ENTONCES no se rinde: sigue intentando con la última espera de la serie y la frecu no se cierra.
// AC2: CUANDO la app vuelve a la vista mientras el invitado sigue intentando ENTONCES corta la espera en curso, intenta enseguida y vuelve a empezar la serie de intentos; solo si esa serie se agota sin volver, la frecu se cierra con `host_unreachable`.
// AC3: CUANDO la app está a la vista, o el invitado sigue el plan de caída de una frecu con traspaso ENTONCES la reconexión se rinde como hoy, al agotar sus intentos o sus pasos.
// AC4: CUANDO un invitado deja de enviar latidos ENTONCES el anfitrión de la app lo da por caído a los 60 s sin mensajes suyos y, en las pruebas, el plazo sigue siendo `NetworkConstants.peerTimeout`.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/network_constants.dart';
import 'package:frecu/core/network/network_return.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/room_reconnection.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';

/// Cliente de señalización de mentira: responde el `join` con un `welcome`,
/// deja tirar la red y, con [connectError], no deja volver.
class _FakeClient extends SignalingClientDataSource {
  final _messages = StreamController<SignalingMessage>.broadcast();
  final _connection = StreamController<bool>.broadcast();
  bool _connected = false;

  /// Intentos de conexión.
  int connects = 0;

  /// Lo que lanza conectar; nulo si conecta.
  Exception? connectError;

  @override
  bool get isConnected => _connected;

  @override
  Stream<SignalingMessage> get messages => _messages.stream;

  @override
  Stream<bool> get connectionState => _connection.stream;

  @override
  Future<void> connect(Uri uri, {String? pin}) async {
    connects++;
    await disconnect();
    final error = connectError;
    if (error != null) throw error;
    _connected = true;
    _connection.add(true);
  }

  @override
  void send(SignalingMessage message) {
    if (!_connected || message is! SignalingJoinMessage) return;
    scheduleMicrotask(
      () => _messages.add(
        SignalingMessage.welcome(
          peerId: 'peer_2',
          participants: [
            const Participant(
              id: 'peer_1',
              displayName: 'Andrés',
              isHost: true,
            ),
            Participant(id: 'peer_2', displayName: message.displayName),
          ],
          roomName: 'Ruta 40',
        ),
      ),
    );
  }

  @override
  Future<void> disconnect() async => drop();

  /// Se cae la red.
  void drop() {
    if (!_connected) return;
    _connected = false;
    _connection.add(false);
  }

  @override
  Future<void> dispose() async {
    await _messages.close();
    await _connection.close();
  }
}

/// Espera hasta que [done] sea verdadero o pasen [limit].
Future<void> _until(
  bool Function() done, {
  Duration limit = const Duration(seconds: 5),
}) async {
  final clock = Stopwatch()..start();
  while (!done()) {
    if (clock.elapsed > limit) fail('No pasó a tiempo');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Bucle de reintentos sin red que vigilar, con esperas de [base] y el
/// doble, y [maxAttempts] intentos.
RejoinLoop _loop({required Duration base, required int maxAttempts}) =>
    RejoinLoop(
      networkReturn: NetworkReturnWatcher(
        interfaces: () async => [],
        pollInterval: const Duration(milliseconds: 5),
      ),
      baseDelay: base,
      maxAttempts: maxAttempts,
    );

void main() {
  group('RejoinLoop', () {
    test('AC1: fuera de la vista no se rinde al agotar los intentos y sigue '
        'con la última espera de la serie', () async {
      final loop = _loop(base: const Duration(milliseconds: 5), maxAttempts: 2);
      final attempts = <int>[];
      final waits = <Duration>[];
      var running = true;
      var gaveUp = false;

      final run = loop.run(
        active: () => running,
        onWaiting: (retryIn, _) {
          if (retryIn > Duration.zero) waits.add(retryIn);
        },
        attempt: (n) async {
          attempts.add(n);
          return false;
        },
        onGiveUp: () => gaveUp = true,
        keepTrying: () => true,
      );

      await _until(() => attempts.length >= 6);
      running = false;
      await run;

      expect(gaveUp, isFalse);
      expect(waits.take(2), const [
        Duration(milliseconds: 5),
        Duration(milliseconds: 10),
      ]);
      expect(waits.skip(2), everyElement(const Duration(milliseconds: 10)));
    });

    test('AC2: al volver a la vista corta la espera, intenta enseguida y '
        'vuelve a empezar la serie antes de rendirse', () async {
      final loop = _loop(
        base: const Duration(milliseconds: 300),
        maxAttempts: 2,
      );
      final clock = Stopwatch()..start();
      final attempts = <int, Duration>{};
      final waits = <Duration>[];
      var holding = true;
      Duration? backInView;
      var gaveUp = false;

      await loop.run(
        active: () => !gaveUp,
        onWaiting: (retryIn, attempt) {
          if (retryIn == Duration.zero) return;
          waits.add(retryIn);
          // La tercera espera ya es fuera de la vista: a los 50 ms vuelve.
          if (attempt == 3) {
            Timer(const Duration(milliseconds: 50), () {
              holding = false;
              backInView = clock.elapsed;
            });
          }
        },
        attempt: (n) async {
          attempts[n] = clock.elapsed;
          return false;
        },
        onGiveUp: () => gaveUp = true,
        keepTrying: () => holding,
      );

      expect(gaveUp, isTrue);
      expect(attempts.keys, [1, 2, 3, 4, 5]);
      expect(waits, const [
        Duration(milliseconds: 300),
        Duration(milliseconds: 600),
        Duration(milliseconds: 600),
        Duration(milliseconds: 300),
        Duration(milliseconds: 600),
      ]);
      // El tercer intento no espera los 600 ms: sale al volver a la vista.
      expect(
        attempts[3]! - backInView!,
        lessThan(const Duration(milliseconds: 300)),
      );
    });

    test('AC3: a la vista se rinde al agotar los intentos', () async {
      final loop = _loop(base: const Duration(milliseconds: 5), maxAttempts: 3);
      var attempts = 0;
      var gaveUp = false;

      await loop.run(
        active: () => !gaveUp,
        onWaiting: (_, _) {},
        attempt: (_) async {
          attempts++;
          return false;
        },
        onGiveUp: () => gaveUp = true,
        keepTrying: () => false,
      );

      expect(gaveUp, isTrue);
      expect(attempts, 3);
    });

    test('AC3: con los pasos de un plan de caída se rinde al agotarlos '
        'aunque la app no esté a la vista', () async {
      final loop = _loop(base: const Duration(milliseconds: 5), maxAttempts: 5);
      var attempts = 0;
      var gaveUp = false;

      await loop.run(
        active: () => !gaveUp,
        onWaiting: (_, _) {},
        attempt: (_) async {
          attempts++;
          return false;
        },
        onGiveUp: () => gaveUp = true,
        waits: const [Duration(milliseconds: 5), Duration(milliseconds: 10)],
        keepTrying: () => true,
      );

      expect(gaveUp, isTrue);
      expect(attempts, 2);
    });
  });

  group('RoomRepositoryImpl', () {
    late _FakeClient client;
    late RoomRepositoryImpl repository;
    late List<RoomStatus> statuses;
    late StreamSubscription<RoomStatus> statusSub;
    var holding = true;

    setUp(() async {
      holding = true;
      client = _FakeClient();
      repository = RoomRepositoryImpl(
        serverDataSource: SignalingServerDataSource(),
        clientDataSource: client,
        networkInterfacesProvider: () async => [],
        networkReturnPollInterval: const Duration(milliseconds: 5),
        reconnectBaseDelay: const Duration(milliseconds: 10),
        maxReconnectAttempts: 2,
        welcomeTimeout: const Duration(milliseconds: 200),
        rejoinWelcomeTimeout: const Duration(milliseconds: 50),
        keepReconnecting: () => holding,
      );
      statuses = [];
      statusSub = repository.watchStatus().listen(statuses.add);
      final joined = await repository.joinRoom(
        hostAddress: '192.168.43.1',
        port: 47800,
        accessCode: '4821',
        displayName: 'Ana',
      );
      expect(joined.isSuccess, isTrue);
    });

    tearDown(() async {
      await statusSub.cancel();
      await repository.dispose();
      await client.dispose();
    });

    Iterable<RoomStatus> closures() => statuses.where(
      (s) => s.maybeWhen(closed: (_) => true, orElse: () => false),
    );

    bool closed() => closures().isNotEmpty;

    test('AC1: fuera de la vista el invitado sigue intentando sin cerrar la '
        'frecu', () async {
      client
        ..connectError = const SocketException('Sin red')
        ..drop();

      // La unión más dos intentos agotan la serie; sigue intentando.
      await _until(() => client.connects >= 1 + 6);

      expect(closed(), isFalse);
      expect(
        statuses.last.maybeWhen(
          reconnecting: (_, _) => true,
          orElse: () => false,
        ),
        isTrue,
      );
    });

    test('AC2: al volver a la vista, si la red sigue sin volver, la frecu se '
        'cierra con host_unreachable', () async {
      client
        ..connectError = const SocketException('Sin red')
        ..drop();
      await _until(() => client.connects >= 1 + 4);
      expect(closed(), isFalse);

      holding = false;
      await _until(closed);

      expect(closures(), [const RoomStatus.closed(reason: 'host_unreachable')]);
    });

    test('AC2: al volver a la vista con la red de vuelta, el invitado vuelve '
        'a la frecu', () async {
      client
        ..connectError = const SocketException('Sin red')
        ..drop();
      await _until(() => client.connects >= 1 + 4);

      client.connectError = null;
      holding = false;
      await _until(() => statuses.last == const RoomStatus.connected());

      expect(closed(), isFalse);
    });
  });

  group('SignalingServerDataSource', () {
    test('AC4: el anfitrión de la app espera 60 s los latidos de un '
        'invitado', () {
      expect(
        SignalingServerDataSource.guestHeartbeatTimeout,
        const Duration(seconds: 60),
      );
      expect(
        SignalingServerDataSource.guestHeartbeatTimeout,
        greaterThan(NetworkConstants.peerTimeout),
      );
    });

    test('AC4: en las pruebas el plazo sigue siendo el del latido', () {
      expect(
        SignalingServerDataSource().peerTimeout,
        NetworkConstants.peerTimeout,
      );
    });
  });
}
