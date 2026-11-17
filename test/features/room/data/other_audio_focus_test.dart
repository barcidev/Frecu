// Otras apps siguen sonando en la frecu: en Android, flutter_webrtc no maneja
// el foco y la sesión pide `gainTransientMayDuck` solo cuando se le pide
// bajar a las demás apps; en iOS la categoría se mezcla (`mixWithOthers`) en
// `audio_session` y en WebRTC, también al cambiar la ruta.
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:mocktail/mocktail.dart';

class _MockSession extends Mock implements AudioSession {}

/// Lo que se pidió a WebRTC y al puerto de salida de iOS.
class _WebRtc {
  final android = <AndroidAudioConfiguration>[];
  final apple = <AppleAudioConfiguration>[];
  final ports = <AVAudioSessionPortOverride>[];

  Future<void> configureAndroid(AndroidAudioConfiguration config) async =>
      android.add(config);

  Future<void> configureApple(AppleAudioConfiguration config) async =>
      apple.add(config);

  Future<void> overridePort(AVAudioSessionPortOverride port) async =>
      ports.add(port);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const AudioSessionConfiguration.speech());
  });

  late _MockSession session;
  late _WebRtc webRtc;

  setUp(() {
    session = _MockSession();
    webRtc = _WebRtc();
    when(() => session.getDevices()).thenAnswer((_) async => {});
    when(() => session.devicesStream).thenAnswer((_) => const Stream.empty());
    when(() => session.configure(any())).thenAnswer((_) async {});
    when(() => session.setActive(any())).thenAnswer((_) async => true);
  });

  AudioSessionDataSource source({required bool android}) =>
      AudioSessionDataSource(
        session: session,
        communicationRouteSetter: (_, _) async => true,
        webRtcDeviceChanges: const Stream.empty(),
        androidWebRtcConfigurer: webRtc.configureAndroid,
        appleWebRtcConfigurer: webRtc.configureApple,
        iosPortOverrider: webRtc.overridePort,
        isAndroid: android,
        isIos: !android,
      );

  AudioSessionConfiguration configured() =>
      verify(() => session.configure(captureAny())).captured.single
          as AudioSessionConfiguration;

  group('Android', () {
    test('AC1: al activar, flutter_webrtc queda sin foco, la sesión usa '
        'gainTransientMayDuck y no se pide foco', () async {
      await source(android: true).activate();

      expect(webRtc.android.single.manageAudioFocus, isFalse);
      expect(
        configured().androidAudioFocusGainType,
        AndroidAudioFocusGainType.gainTransientMayDuck,
      );
      verifyNever(() => session.setActive(any()));
    });

    test('AC1: bajar a las demás apps pide el foco y dejar de bajarlas lo '
        'suelta', () async {
      final android = source(android: true);
      await android.activate();

      await android.duckOthers(true);
      await android.duckOthers(false);

      verifyInOrder([
        () => session.setActive(true),
        () => session.setActive(false),
      ]);
    });
  });

  group('iOS', () {
    test('AC4: al activar, la categoría se mezcla con otras apps en '
        'audio_session y en WebRTC', () async {
      await source(android: false).activate();

      final options = configured().avAudioSessionCategoryOptions!;
      expect(
        options.contains(AVAudioSessionCategoryOptions.mixWithOthers),
        isTrue,
      );
      expect(
        options.contains(AVAudioSessionCategoryOptions.defaultToSpeaker),
        isTrue,
      );
      verify(() => session.setActive(true)).called(1);
      final apple = webRtc.apple.single;
      expect(apple.appleAudioCategory, AppleAudioCategory.playAndRecord);
      expect(
        apple.appleAudioCategoryOptions,
        contains(AppleAudioCategoryOption.mixWithOthers),
      );
    });

    test(
      'AC4: altavoz, auricular y Bluetooth mantienen mixWithOthers y solo '
      'el altavoz o el Bluetooth preferido llevan defaultToSpeaker',
      () async {
        final ios = source(android: false);

        await ios.setSpeakerphoneOn(true);
        await ios.setSpeakerphoneOn(false);
        await ios.setSpeakerphoneOnButPreferBluetooth();

        expect(webRtc.apple, hasLength(3));
        for (final config in webRtc.apple) {
          expect(
            config.appleAudioCategoryOptions,
            contains(AppleAudioCategoryOption.mixWithOthers),
          );
          expect(config.appleAudioCategory, AppleAudioCategory.playAndRecord);
        }
        expect(
          [
            for (final config in webRtc.apple)
              config.appleAudioCategoryOptions!.contains(
                AppleAudioCategoryOption.defaultToSpeaker,
              ),
          ],
          [true, false, true],
        );
        expect(webRtc.ports, [
          AVAudioSessionPortOverride.speaker,
          AVAudioSessionPortOverride.none,
          AVAudioSessionPortOverride.none,
        ]);
      },
    );

    test('AC4: pedir bajar a las demás apps no cambia nada', () async {
      final ios = source(android: false);

      await ios.duckOthers(true);
      await ios.duckOthers(false);

      verifyNever(() => session.setActive(any()));
      expect(webRtc.apple, isEmpty);
    });
  });
}
