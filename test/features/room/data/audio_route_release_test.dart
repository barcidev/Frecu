// Al salir de la frecu, la sesión de audio suelta el dispositivo de
// comunicación que fijó `frecu/audio_route` (Bluetooth SCO o altavoz).
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:mocktail/mocktail.dart';

class _MockSession extends Mock implements AudioSession {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockSession session;
  late List<String> routes;

  setUp(() {
    session = _MockSession();
    routes = [];
    when(() => session.setActive(any())).thenAnswer((_) async => true);
  });

  AudioSessionDataSource source({
    required bool android,
    Future<bool> Function(String route, String? name)? route,
  }) => AudioSessionDataSource(
    session: session,
    communicationRouteSetter:
        route ??
        (route, name) async {
          routes.add(route);
          return true;
        },
    webRtcDeviceChanges: const Stream.empty(),
    isAndroid: android,
    isIos: !android,
  );

  test('AC2: en Android, desactivar la sesión suelta el dispositivo de '
      'comunicación', () async {
    await source(android: true).deactivate();

    verify(() => session.setActive(false)).called(1);
    expect(routes, ['none']);
  });

  test('AC2: si soltarlo falla, solo se registra', () async {
    final failing = source(
      android: true,
      route: (route, _) async => throw Exception('sin canal'),
    );

    await expectLater(failing.deactivate(), completes);
  });

  test('AC2: en iOS no se usa el canal nativo de Android', () async {
    await source(android: false).deactivate();

    expect(routes, isEmpty);
  });
}
